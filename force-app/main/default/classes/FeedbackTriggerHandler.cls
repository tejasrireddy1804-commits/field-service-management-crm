public with sharing class FeedbackTriggerHandler {

    // Recalculate each technician's average rating
    public static void updateAverageRatings(List<Feedback__c> changedFeedback) {

        Set<Id> workOrderIds = new Set<Id>();
        for (Feedback__c f : changedFeedback) {
            if (f.Work_Order__c != null) {
                workOrderIds.add(f.Work_Order__c);
            }
        }
        if (workOrderIds.isEmpty()) {
            return;
        }

        Set<Id> technicianIds = new Set<Id>();
        for (Work_Order__c wo : [
                SELECT Technician__c FROM Work_Order__c
                WHERE Id IN :workOrderIds AND Technician__c != null]) {
            technicianIds.add(wo.Technician__c);
        }
        if (technicianIds.isEmpty()) {
            return;
        }

        Map<Id, Decimal> totals = new Map<Id, Decimal>();
        Map<Id, Integer> counts = new Map<Id, Integer>();

        for (Feedback__c f : [
                SELECT Rating__c, Work_Order__r.Technician__c
                FROM Feedback__c
                WHERE Work_Order__r.Technician__c IN :technicianIds
                  AND Rating__c != null]) {

            Id techId = f.Work_Order__r.Technician__c;
            Decimal rating = Decimal.valueOf(f.Rating__c);

            totals.put(techId, (totals.containsKey(techId) ? totals.get(techId) : 0) + rating);
            counts.put(techId, (counts.containsKey(techId) ? counts.get(techId) : 0) + 1);
        }

        List<Technician__c> toUpdate = new List<Technician__c>();
        for (Id techId : technicianIds) {
            Integer count = counts.containsKey(techId) ? counts.get(techId) : 0;
            Decimal average = (count == 0)
                ? null
                : (totals.get(techId) / count).setScale(2, RoundingMode.HALF_UP);

            toUpdate.add(new Technician__c(Id = techId, Average_Rating__c = average));
        }

        update toUpdate;
    }

    // Alert the manager when a rating is 1 or 2
    public static void createLowRatingTasks(
            List<Feedback__c> newFeedback, Map<Id, Feedback__c> oldMap) {

        List<Feedback__c> lowOnes = new List<Feedback__c>();
        Set<Id> workOrderIds = new Set<Id>();

        for (Feedback__c f : newFeedback) {
            if (!isLow(f.Rating__c) || f.Work_Order__c == null) {
                continue;
            }
            Boolean wasLowBefore = oldMap != null
                && oldMap.containsKey(f.Id)
                && isLow(oldMap.get(f.Id).Rating__c);

            if (!wasLowBefore) {
                lowOnes.add(f);
                workOrderIds.add(f.Work_Order__c);
            }
        }
        if (lowOnes.isEmpty()) {
            return;
        }

        Map<Id, Work_Order__c> jobs = new Map<Id, Work_Order__c>([
            SELECT Id, Name, OwnerId, Technician__r.Name
            FROM Work_Order__c
            WHERE Id IN :workOrderIds
        ]);

        List<Task> tasks = new List<Task>();
        for (Feedback__c f : lowOnes) {
            Work_Order__c wo = jobs.get(f.Work_Order__c);
            if (wo == null) {
                continue;
            }

            Id ownerId = String.valueOf(wo.OwnerId).startsWith('005')
                ? wo.OwnerId : UserInfo.getUserId();

            String technicianName = wo.Technician__r != null ? wo.Technician__r.Name : 'not assigned';

            tasks.add(new Task(
                Subject = 'Low rating (' + f.Rating__c + '): follow up on ' + wo.Name,
                Description = 'Technician: ' + technicianName + '\n'
                    + 'Rating: ' + f.Rating__c + ' out of 5\n'
                    + 'Comments: ' + (String.isBlank(f.Comments__c) ? '(none)' : f.Comments__c),
                WhatId = wo.Id,
                OwnerId = ownerId,
                ActivityDate = Date.today().addDays(1),
                Priority = 'High',
                Status = 'Not Started'
            ));
        }

        if (!tasks.isEmpty()) {
            insert tasks;
        }
    }

    private static Boolean isLow(String rating) {
        return rating == '1' || rating == '2';
    }
}