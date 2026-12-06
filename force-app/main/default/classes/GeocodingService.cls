public with sharing class GeocodingService {

    // Nominatim requires an identifying User-Agent (use your real email)
    private static final String USER_AGENT =
        'FieldServiceCRM-Learning/1.0 (tejasrireddy.1804@gmail.com)';

    private static final String ENDPOINT =
        'https://nominatim.openstreetmap.org/search?format=json&limit=1&q=';

    // Carries the two numbers back to the caller
    public class GeoResult {
        public Decimal latitude;
        public Decimal longitude;

        public GeoResult(Decimal latitude, Decimal longitude) {
            this.latitude = latitude;
            this.longitude = longitude;
        }
    }

    // Builds "Street, City, Postal Code, India" from the job's address fields
    public static String buildAddress(Work_Order__c wo) {
        List<String> parts = new List<String>();

        if (String.isNotBlank(wo.Service_Street__c)) {
            parts.add(wo.Service_Street__c);
        }
        if (String.isNotBlank(wo.Service_City__c)) {
            parts.add(wo.Service_City__c);
        }
        if (String.isNotBlank(wo.Service_Postal_Code__c)) {
            parts.add(wo.Service_Postal_Code__c);
        }

        if (parts.isEmpty()) {
            return null;
        }

        parts.add('India');
        return String.join(parts, ', ');
    }

    // Returns the coordinates for an address, or null if not found
    public static GeoResult geocode(String address) {

        if (String.isBlank(address)) {
            return null;
        }

        HttpRequest req = new HttpRequest();
        req.setEndpoint(ENDPOINT + EncodingUtil.urlEncode(address, 'UTF-8'));
        req.setMethod('GET');
        req.setHeader('User-Agent', USER_AGENT);
        req.setTimeout(20000);

        try {
            HttpResponse res = new Http().send(req);

            if (res.getStatusCode() != 200) {
                System.debug(LoggingLevel.WARN,
                    'Geocoding failed. Status: ' + res.getStatusCode());
                return null;
            }

            Object parsed = JSON.deserializeUntyped(res.getBody());

            // A good reply is a list. Anything else is an error message.
            if (!(parsed instanceof List<Object>)) {
                return null;
            }

            List<Object> results = (List<Object>) parsed;
            if (results.isEmpty()) {
                System.debug(LoggingLevel.WARN,
                    'No geocoding match for: ' + address);
                return null;
            }

            Map<String, Object> first = (Map<String, Object>) results[0];

            Decimal lat = Decimal.valueOf((String) first.get('lat'));
            Decimal lng = Decimal.valueOf((String) first.get('lon'));

            return new GeoResult(lat, lng);

        } catch (Exception e) {
            // Timeouts, bad JSON, and so on: log it and let the caller continue
            System.debug(LoggingLevel.ERROR,
                'Geocoding error for "' + address + '": ' + e.getMessage());
            return null;
        }
    }
}