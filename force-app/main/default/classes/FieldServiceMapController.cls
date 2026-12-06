public with sharing class FieldServiceMapController {

    public class MapMarker {
        @AuraEnabled public String id;
        @AuraEnabled public String kind;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public String status;
        @AuraEnabled public Decimal latitude;
        @AuraEnabled public Decimal longitude;
    }

    @AuraEnabled(cacheable=true)
    public static List<MapMarker> getMarkers() {

        List<MapMarker> markers = new List<MapMarker>();

        for (Technician__c t : [
                SELECT Id, Name, Skills__c, Status__c, Average_Rating__c,
                       Location__Latitude__s, Location__Longitude__s
                FROM Technician__c
                WHERE Location__Latitude__s != null
                  AND Location__Longitude__s != null
                WITH USER_MODE
                LIMIT 200]) {

            MapMarker m = new MapMarker();
            m.id = t.Id;
            m.kind = 'Technician';
            m.title = t.Name;
            m.status = t.Status__c;
            m.description = 'Skills: ' + (t.Skills__c == null ? '-' : t.Skills__c.replace(';', ', '))
                + ' | Status: ' + t.Status__c
                + ' | Rating: ' + (t.Average_Rating__c == null ? 'none yet' : String.valueOf(t.Average_Rating__c));
            m.latitude = t.Location__Latitude__s;
            m.longitude = t.Location__Longitude__s;
            markers.add(m);
        }

        for (Work_Order__c w : [
                SELECT Id, Name, Service_Type__c, Priority__c, Status__c,
                       Technician__r.Name,
                       Service_Location__Latitude__s, Service_Location__Longitude__s
                FROM Work_Order__c
                WHERE Status__c IN ('New', 'Assigned', 'In Progress')
                  AND Service_Location__Latitude__s != null
                  AND Service_Location__Longitude__s != null
                WITH USER_MODE
                LIMIT 200]) {

            MapMarker m = new MapMarker();
            m.id = w.Id;
            m.kind = 'Job';
            m.title = w.Name + ' - ' + w.Service_Type__c;
            m.status = w.Status__c;
            m.description = 'Priority: ' + w.Priority__c
                + ' | Status: ' + w.Status__c
                + ' | Technician: ' + (w.Technician__r == null ? 'not assigned' : w.Technician__r.Name);
            m.latitude = w.Service_Location__Latitude__s;
            m.longitude = w.Service_Location__Longitude__s;
            markers.add(m);
        }

        return markers;
    }
}