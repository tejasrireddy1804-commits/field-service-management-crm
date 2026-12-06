@isTest
private class GeocodingServiceTest {

    @isTest
    static void returnsCoordinatesWhenFound() {
        Test.setMock(HttpCalloutMock.class, GeocodingMock.found('17.4435', '78.3772'));

        GeocodingService.GeoResult r = GeocodingService.geocode('HITEC City, Hyderabad');

        System.assertNotEquals(null, r, 'A result should be returned');
        System.assertEquals(17.4435, r.latitude, 'Latitude should be converted to a number');
        System.assertEquals(78.3772, r.longitude, 'Longitude should be converted to a number');
    }

    @isTest
    static void returnsNullWhenAddressNotFound() {
        Test.setMock(HttpCalloutMock.class, GeocodingMock.notFound());

        System.assertEquals(null, GeocodingService.geocode('Nowhere Land'));
    }

    @isTest
    static void returnsNullOnServerError() {
        Test.setMock(HttpCalloutMock.class, new GeocodingMock(500, 'Server error'));

        System.assertEquals(null, GeocodingService.geocode('HITEC City, Hyderabad'));
    }

    @isTest
    static void returnsNullOnRateLimit() {
        Test.setMock(HttpCalloutMock.class, new GeocodingMock(429, 'Too many requests'));

        System.assertEquals(null, GeocodingService.geocode('HITEC City, Hyderabad'));
    }

    @isTest
    static void returnsNullOnInvalidJson() {
        Test.setMock(HttpCalloutMock.class, new GeocodingMock(200, 'this is not json'));

        System.assertEquals(null, GeocodingService.geocode('HITEC City, Hyderabad'));
    }

    @isTest
    static void returnsNullWhenReplyIsNotAList() {
        Test.setMock(HttpCalloutMock.class, new GeocodingMock(200, '{"error":"bad request"}'));

        System.assertEquals(null, GeocodingService.geocode('HITEC City, Hyderabad'));
    }

    @isTest
    static void blankAddressMakesNoCallout() {
        // No mock is set. A real callout here would fail the test.
        System.assertEquals(null, GeocodingService.geocode(''));
        System.assertEquals(null, GeocodingService.geocode(null));
    }

    @isTest
    static void buildsFullAddress() {
        Work_Order__c wo = new Work_Order__c(
            Service_Street__c = 'Madhapur Main Road',
            Service_City__c = 'Hyderabad',
            Service_Postal_Code__c = '500081');

        System.assertEquals('Madhapur Main Road, Hyderabad, 500081, India',
            GeocodingService.buildAddress(wo));
    }

    @isTest
    static void buildsPartialAddressAndSkipsBlanks() {
        Work_Order__c wo = new Work_Order__c(Service_City__c = 'Hyderabad');

        System.assertEquals('Hyderabad, India', GeocodingService.buildAddress(wo));
    }

    @isTest
    static void returnsNullWhenNoAddressFields() {
        System.assertEquals(null, GeocodingService.buildAddress(new Work_Order__c()));
    }
}