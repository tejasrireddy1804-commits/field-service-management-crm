@isTest
private class FeedbackAverageTest {

    private static Work_Order__c createJob(Id accountId, Id contactId, Id technicianId) {
        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            accountId, contactId, 'AC Repair', 17.4435, 78.3772, System.now().addDays(3));
        wo.Technician__c = technicianId;
        insert wo;
        return wo;
    }

    private static Feedback__c feedback(Id workOrderId, String rating) {
        return new Feedback__c(Work_Order__c = workOrderId, Rating__c = rating);
    }

    private static Decimal averageOf(Id technicianId) {
        return [SELECT Average_Rating__c FROM Technician__c WHERE Id = :technicianId].Average_Rating__c;
    }

    @isTest
    static void calculatesAverageOfTwoRatings() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Technician__c t = TestDataFactory.createTechnician(
            'Rated Tech', 'AC Repair', 'Available', 17.4435, 78.3772, 5);
        Work_Order__c job1 = createJob(a.Id, c.Id, t.Id);
        Work_Order__c job2 = createJob(a.Id, c.Id, t.Id);

        Test.startTest();
        insert new List<Feedback__c>{ feedback(job1.Id, '5'), feedback(job2.Id, '3') };
        Test.stopTest();

        System.assertEquals(4.00, averageOf(t.Id));
    }

    @isTest
    static void recalculatesWhenRatingChanges() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Technician__c t = TestDataFactory.createTechnician(
            'Rated Tech', 'AC Repair', 'Available', 17.4435, 78.3772, 5);
        Work_Order__c job = createJob(a.Id, c.Id, t.Id);

        Feedback__c fb = feedback(job.Id, '5');
        insert fb;
        System.assertEquals(5.00, averageOf(t.Id));

        Test.startTest();
        update new Feedback__c(Id = fb.Id, Rating__c = '2');
        Test.stopTest();

        System.assertEquals(2.00, averageOf(t.Id));
    }

    @isTest
    static void recalculatesWhenFeedbackIsDeleted() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Technician__c t = TestDataFactory.createTechnician(
            'Rated Tech', 'AC Repair', 'Available', 17.4435, 78.3772, 5);
        Work_Order__c job1 = createJob(a.Id, c.Id, t.Id);
        Work_Order__c job2 = createJob(a.Id, c.Id, t.Id);

        Feedback__c keep = feedback(job1.Id, '5');
        Feedback__c remove = feedback(job2.Id, '1');
        insert new List<Feedback__c>{ keep, remove };
        System.assertEquals(3.00, averageOf(t.Id));

        Test.startTest();
        delete remove;
        Test.stopTest();

        System.assertEquals(5.00, averageOf(t.Id));
    }

    @isTest
    static void clearsAverageWhenLastFeedbackIsDeleted() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Technician__c t = TestDataFactory.createTechnician(
            'Rated Tech', 'AC Repair', 'Available', 17.4435, 78.3772, 5);
        Work_Order__c job = createJob(a.Id, c.Id, t.Id);

        Feedback__c fb = feedback(job.Id, '4');
        insert fb;

        Test.startTest();
        delete fb;
        Test.stopTest();

        System.assertEquals(null, averageOf(t.Id));
    }

    @isTest
    static void keepsTechniciansSeparate() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Technician__c t1 = TestDataFactory.createTechnician(
            'Tech One', 'AC Repair', 'Available', 17.4435, 78.3772, 5);
        Technician__c t2 = TestDataFactory.createTechnician(
            'Tech Two', 'AC Repair', 'Available', 17.4401, 78.3489, 5);
        Work_Order__c job1 = createJob(a.Id, c.Id, t1.Id);
        Work_Order__c job2 = createJob(a.Id, c.Id, t2.Id);

        Test.startTest();
        insert new List<Feedback__c>{ feedback(job1.Id, '5'), feedback(job2.Id, '2') };
        Test.stopTest();

        System.assertEquals(5.00, averageOf(t1.Id));
        System.assertEquals(2.00, averageOf(t2.Id));
    }

    @isTest
    static void feedbackOnUnassignedJobDoesNotFail() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Work_Order__c job = createJob(a.Id, c.Id, null);

        Test.startTest();
        insert feedback(job.Id, '4');
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM Feedback__c WHERE Work_Order__c = :job.Id]);
    }
}