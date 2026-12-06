@isTest
private class GeocodeAndAssignQueueableTest {

    private static Datetime futureDate() {
        return System.now().addDays(3);
    }

    private static Integer taskCount(Id jobId) {
        return [SELECT COUNT() FROM Task WHERE WhatId = :jobId];
    }

    // 1. Address found, so the job is geocoded and assigned
    @isTest
    static void geocodesAndAssignsJob() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Technician__c tech = TestDataFactory.createTechnician(
            'Near Tech', 'AC Repair', 'Available', 17.4401, 78.3489, 5);

        Test.setMock(HttpCalloutMock.class, GeocodingMock.found('17.4435', '78.3772'));

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', null, null, futureDate());

        Test.startTest();
        insert wo;
        Test.stopTest();   // the queueable runs here

        Work_Order__c result = [
            SELECT Status__c, Technician__c, Assignment_Attempts__c,
                   Service_Location__Latitude__s
            FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals('Assigned', result.Status__c);
        System.assertEquals(tech.Id, result.Technician__c);
        System.assertEquals(17.4435, result.Service_Location__Latitude__s,
            'Coordinates from the geocoder should be saved');
        System.assertEquals(1, Integer.valueOf(result.Assignment_Attempts__c));
        System.assertEquals(0, taskCount(wo.Id), 'No Task when assignment succeeds');
    }

    // 2. First attempt, address not found: retry later, no Task yet
    @isTest
    static void addressNotFoundOnFirstAttemptWaitsForRetry() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Test.setMock(HttpCalloutMock.class, GeocodingMock.notFound());

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', null, null, futureDate());

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Status__c, Technician__c, Assignment_Attempts__c
            FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals('New', result.Status__c);
        System.assertEquals(null, result.Technician__c);
        System.assertEquals(1, Integer.valueOf(result.Assignment_Attempts__c));
        System.assertEquals(0, taskCount(wo.Id), 'A retry is pending, so no Task yet');
    }

    // 3. Third attempt, address still not found: create the Task
    @isTest
    static void createsTaskAfterMaxAttempts() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Test.setMock(HttpCalloutMock.class, GeocodingMock.notFound());

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', null, null, futureDate());
        wo.Assignment_Attempts__c = 2;   // two attempts already used

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Status__c, Assignment_Attempts__c
            FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals('New', result.Status__c);
        System.assertEquals(3, Integer.valueOf(result.Assignment_Attempts__c));
        System.assertEquals(1, taskCount(wo.Id), 'Out of attempts, so a Task is created');
    }

    // 4. Address found but no technician qualifies, on the last attempt
    @isTest
    static void createsTaskWhenGeocodedButNoTechnician() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        // No technicians exist, so nobody can be assigned

        Test.setMock(HttpCalloutMock.class, GeocodingMock.found('17.4435', '78.3772'));

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', null, null, futureDate());
        wo.Assignment_Attempts__c = 2;

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Status__c, Technician__c, Service_Location__Latitude__s
            FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals('New', result.Status__c);
        System.assertEquals(null, result.Technician__c);
        System.assertEquals(17.4435, result.Service_Location__Latitude__s,
            'The address was found, so coordinates should still be saved');
        System.assertEquals(1, taskCount(wo.Id));
    }

    // 5. Geocoded but no technician on the first attempt: waits for retry
    @isTest
    static void noTechnicianOnFirstAttemptWaitsForRetry() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Test.setMock(HttpCalloutMock.class, GeocodingMock.found('17.4435', '78.3772'));

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', null, null, futureDate());

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Status__c, Assignment_Attempts__c
            FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals('New', result.Status__c);
        System.assertEquals(1, Integer.valueOf(result.Assignment_Attempts__c));
        System.assertEquals(0, taskCount(wo.Id));
    }

    // 6. A job with no coordinates and no address gets a Task immediately
    @isTest
    static void noLocationAtAllCreatesTaskImmediately() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', null, null, futureDate());
        wo.Service_Street__c = null;
        wo.Service_City__c = null;
        wo.Service_Postal_Code__c = null;

        Test.startTest();
        insert wo;
        Test.stopTest();

        System.assertEquals(1, taskCount(wo.Id));
    }

    // 7. Twelve jobs at once: the first batch of 10 is handled in one run
    @isTest
    static void processesOneBatchOfTen() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        TestDataFactory.createTechnician(
            'Bulk Tech', 'Plumbing', 'Available', 17.4401, 78.3489, 50);

        Test.setMock(HttpCalloutMock.class, GeocodingMock.found('17.4435', '78.3772'));

        Datetime whe = futureDate();
        List<Work_Order__c> jobs = new List<Work_Order__c>();
        for (Integer i = 0; i < 12; i++) {
            jobs.add(TestDataFactory.buildWorkOrder(
                a.Id, c.Id, 'Plumbing', null, null, whe));
        }

        Test.startTest();
        insert jobs;
        Test.stopTest();

        Integer assigned = [SELECT COUNT() FROM Work_Order__c WHERE Status__c = 'Assigned'];
        System.assertEquals(10, assigned,
            'One run handles 10 jobs. The other 2 are queued for the next run');
    }
}