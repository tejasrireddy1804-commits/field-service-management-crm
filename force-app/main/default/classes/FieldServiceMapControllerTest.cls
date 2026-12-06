@isTest
private class FieldServiceMapControllerTest {

    private static Integer countKind(List<FieldServiceMapController.MapMarker> markers, String kind) {
        Integer n = 0;
        for (FieldServiceMapController.MapMarker m : markers) {
            if (m.kind == kind) {
                n++;
            }
        }
        return n;
    }

    @isTest
    static void returnsTechniciansAndOpenJobsWithLocation() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        TestDataFactory.createTechnician(
            'Map Tech', 'AC Repair', 'Available', 17.4435, 78.3772, 5);

        Work_Order__c located = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', 17.4435, 78.3772, System.now().addDays(3));
        insert located;

        List<FieldServiceMapController.MapMarker> markers = FieldServiceMapController.getMarkers();

        System.assertEquals(1, countKind(markers, 'Technician'));
        System.assertEquals(1, countKind(markers, 'Job'));
    }

    @isTest
    static void markerCarriesUsefulDetails() {
        TestDataFactory.createTechnician(
            'Detail Tech', 'Plumbing;Electrical', 'Busy', 17.4401, 78.3489, 5);

        List<FieldServiceMapController.MapMarker> markers = FieldServiceMapController.getMarkers();

        System.assertEquals(1, markers.size());
        System.assertEquals('Detail Tech', markers[0].title);
        System.assertEquals(17.4401, markers[0].latitude);
        System.assert(markers[0].description.contains('Plumbing, Electrical'));
        System.assert(markers[0].description.contains('none yet'));
    }
}