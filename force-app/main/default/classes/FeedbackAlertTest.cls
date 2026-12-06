@isTest
private class FeedbackAlertTest {

    private static Work_Order__c createJob() {
        Account a = TestDataFactory.createAccount();
        Contact c = TestDataFactory.createContact(a.Id);
        Technician__c t = TestDataFactory.createTechnician(
            'Alert Tech', 'AC Repair', 'Available', 17.4435, 78.3772, 5);
        Work_Order__c wo = TestDataFactory.buildWorkOrder(
            a.Id, c.Id, 'AC Repair', 17.4435, 78.3772, System.now().addDays(3));
        wo.Technician__c = t.Id;
        insert wo;
        return wo;
    }

    private static Integer alertCount(Id workOrderId) {
        return [SELECT COUNT() FROM Task
                WHERE WhatId = :workOrderId AND Subject LIKE 'Low rating%'];
    }

    @isTest
    static void ratingOneCreatesTask() {
        Work_Order__c job = createJob();

        Test.startTest();
        insert new Feedback__c(Work_Order__c = job.Id, Rating__c = '1', Comments__c = 'Late and rude');
        Test.stopTest();

        System.assertEquals(1, alertCount(job.Id));
        Task t = [SELECT Priority, Description FROM Task
                  WHERE WhatId = :job.Id AND Subject LIKE 'Low rating%' LIMIT 1];
        System.assertEquals('High', t.Priority);
        System.assert(t.Description.contains('Late and rude'));
    }

    @isTest
    static void ratingTwoCreatesTask() {
        Work_Order__c job = createJob();

        Test.startTest();
        insert new Feedback__c(Work_Order__c = job.Id, Rating__c = '2');
        Test.stopTest();

        System.assertEquals(1, alertCount(job.Id));
    }

    @isTest
    static void goodRatingsCreateNoTask() {
        Work_Order__c job = createJob();

        Test.startTest();
        insert new List<Feedback__c>{
            new Feedback__c(Work_Order__c = job.Id, Rating__c = '3'),
            new Feedback__c(Work_Order__c = job.Id, Rating__c = '4'),
            new Feedback__c(Work_Order__c = job.Id, Rating__c = '5')
        };
        Test.stopTest();

        System.assertEquals(0, alertCount(job.Id));
    }

    @isTest
    static void ratingDroppingToLowCreatesTask() {
        Work_Order__c job = createJob();
        Feedback__c fb = new Feedback__c(Work_Order__c = job.Id, Rating__c = '5');
        insert fb;
        System.assertEquals(0, alertCount(job.Id));

        Test.startTest();
        update new Feedback__c(Id = fb.Id, Rating__c = '1');
        Test.stopTest();

        System.assertEquals(1, alertCount(job.Id));
    }

    @isTest
    static void lowToLowDoesNotDuplicate() {
        Work_Order__c job = createJob();
        Feedback__c fb = new Feedback__c(Work_Order__c = job.Id, Rating__c = '1');
        insert fb;

        Test.startTest();
        update new Feedback__c(Id = fb.Id, Rating__c = '2');
        Test.stopTest();

        System.assertEquals(1, alertCount(job.Id), 'No second Task for 1 changing to 2');
    }
}