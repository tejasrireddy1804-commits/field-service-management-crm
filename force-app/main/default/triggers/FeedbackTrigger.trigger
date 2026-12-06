trigger FeedbackTrigger on Feedback__c (after insert, after update, after delete) {

    if (Trigger.isDelete) {
        FeedbackTriggerHandler.updateAverageRatings(Trigger.old);
    } else {
        FeedbackTriggerHandler.updateAverageRatings(Trigger.new);
        FeedbackTriggerHandler.createLowRatingTasks(Trigger.new, Trigger.oldMap);
    }
}