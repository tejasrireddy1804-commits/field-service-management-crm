@isTest
private class TechnicianAssignmentTest {

    // HITEC City is the job location in most tests
    private static final Double JOB_LAT = 17.4435;
    private static final Double JOB_LNG = 78.3772;

    private static Datetime futureDate() {
        return System.now().addDays(3);
    }

    // Test 1: the nearest technician with the right skill is chosen
    @isTest
    static void assignsNearestSkilledTechnician() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Technician__c near = TestDataFactory.createTechnician(
            'Near Tech', 'AC Repair', 'Available', 17.4401, 78.3489, 5);     // Gachibowli
        Technician__c far = TestDataFactory.createTechnician(
            'Far Tech', 'AC Repair', 'Available', 17.3457, 78.5522, 5);      // LB Nagar

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', JOB_LAT, JOB_LNG, futureDate());

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Status__c, Technician__c
            FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals(near.Id, result.Technician__c,
            'The nearest technician should be assigned');
        System.assertEquals('Assigned', result.Status__c,
            'Status should change to Assigned');
    }

    // Test 2: unavailable and wrong-skill technicians are skipped
    @isTest
    static void skipsUnavailableAndWrongSkill() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        // Closest, but on leave
        TestDataFactory.createTechnician(
            'Leave Tech', 'AC Repair', 'On Leave', JOB_LAT, JOB_LNG, 5);
        // Close and available, but wrong skill
        TestDataFactory.createTechnician(
            'Plumber', 'Plumbing', 'Available', 17.4401, 78.3489, 5);
        // Far, but correct on both counts
        Technician__c valid = TestDataFactory.createTechnician(
            'Valid Tech', 'AC Repair', 'Available', 17.3457, 78.5522, 5);

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', JOB_LAT, JOB_LNG, futureDate());

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Technician__c FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals(valid.Id, result.Technician__c,
            'Only the available technician with the right skill qualifies');
    }

    // Test 3: a technician at their daily limit gets no more jobs that day
    @isTest
    static void respectsDailyCapacity() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Technician__c nearLimited = TestDataFactory.createTechnician(
            'Limited Tech', 'Electrical', 'Available', JOB_LAT, JOB_LNG, 1);
        Technician__c farOpen = TestDataFactory.createTechnician(
            'Open Tech', 'Electrical', 'Available', 17.3457, 78.5522, 5);

        Datetime whe= futureDate();
        List<Work_Order__c> jobs = new List<Work_Order__c>{
            TestDataFactory.buildWorkOrder(a.Id, c.Id, 'Electrical', JOB_LAT, JOB_LNG, whe),
            TestDataFactory.buildWorkOrder(a.Id, c.Id, 'Electrical', JOB_LAT, JOB_LNG, whe)
        };

        Test.startTest();
        insert jobs;
        Test.stopTest();

        Map<Id, Work_Order__c> results = new Map<Id, Work_Order__c>([
            SELECT Technician__c FROM Work_Order__c
            WHERE Id IN :new List<Id>{ jobs[0].Id, jobs[1].Id }]);

        System.assertEquals(nearLimited.Id,
            results.get(jobs[0].Id).Technician__c,
            'First job goes to the nearest technician');
        System.assertEquals(farOpen.Id,
            results.get(jobs[1].Id).Technician__c,
            'Second job goes to the next technician because the first is full');
    }

    // Test 4: nobody qualifies, so the job stays New and a Task is created
    @isTest
    static void createsTaskWhenNoTechnicianMatches() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'Solar Installation', JOB_LAT, JOB_LNG, futureDate());

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Status__c, Technician__c
            FROM Work_Order__c WHERE Id = :wo.Id];
        Integer taskCount = [SELECT COUNT() FROM Task WHERE WhatId = :wo.Id];

        System.assertEquals('New', result.Status__c, 'Job should stay New');
        System.assertEquals(null, result.Technician__c,
            'No technician should be assigned');
        System.assertEquals(1, taskCount, 'One Task should be created');
    }

    // Test 5: a job that already has a technician is left alone
    @isTest
    static void doesNotChangePreAssignedJobs() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        Technician__c chosenByDispatcher = TestDataFactory.createTechnician(
            'Dispatcher Pick', 'AC Repair', 'Available', 17.3457, 78.5522, 5);
        TestDataFactory.createTechnician(
            'Closer Tech', 'AC Repair', 'Available', JOB_LAT, JOB_LNG, 5);

        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', JOB_LAT, JOB_LNG, futureDate());
        wo.Technician__c = chosenByDispatcher.Id;

        Test.startTest();
        insert wo;
        Test.stopTest();

        Work_Order__c result = [
            SELECT Technician__c FROM Work_Order__c WHERE Id = :wo.Id];

        System.assertEquals(chosenByDispatcher.Id, result.Technician__c,
            'The dispatcher\'s choice must not be overwritten');
    }

    // Test 6: 200 jobs at once (the limit for one trigger run)
    @isTest
    static void handlesBulkInsert() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);

        TestDataFactory.createTechnician(
            'Bulk Tech', 'Plumbing', 'Available', JOB_LAT, JOB_LNG, 250);

        Datetime whe = futureDate();
        List<Work_Order__c> jobs = new List<Work_Order__c>();
        for (Integer i = 0; i < 200; i++) {
            jobs.add(TestDataFactory.buildWorkOrder(
                a.Id, c.Id, 'Plumbing', JOB_LAT, JOB_LNG, whe));
        }

        Test.startTest();
        insert jobs;
        Test.stopTest();

        Integer assignedCount = [
            SELECT COUNT() FROM Work_Order__c WHERE Status__c = 'Assigned'];
        System.assertEquals(200, assignedCount,
            'All 200 jobs should be assigned without hitting limits');
    }
}