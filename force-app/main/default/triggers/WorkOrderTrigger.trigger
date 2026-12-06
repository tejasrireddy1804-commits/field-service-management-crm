trigger WorkOrderTrigger on Work_Order__c (before insert, after insert) {

    if (Trigger.isBefore && Trigger.isInsert) {
        WorkOrderTriggerHandler.assignTechnicians(Trigger.new);
    }

    if (Trigger.isAfter && Trigger.isInsert) {
        WorkOrderTriggerHandler.handleUnassignedAfterInsert(Trigger.new);
    }
}