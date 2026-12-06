public with sharing class WorkOrderTriggerHandler {

    // BEFORE INSERT: assign jobs that already have coordinates
    public static void assignTechnicians(List<Work_Order__c> newOrders) {

        List<Work_Order__c> ordersToAssign = new List<Work_Order__c>();

        for (Work_Order__c wo : newOrders) {
            Boolean isNew = String.isBlank(wo.Status__c) || wo.Status__c == 'New';
            Boolean noTechnician = wo.Technician__c == null;

            if (isNew && noTechnician) {
                ordersToAssign.add(wo);
            }
        }

        if (ordersToAssign.isEmpty()) {
            return;
        }

        TechnicianAssignmentService.assignTechnicians(ordersToAssign);
    }

    // AFTER INSERT: jobs still unassigned are either geocoded or get a Task
    public static void handleUnassignedAfterInsert(List<Work_Order__c> insertedOrders) {

        List<Id> toGeocode = new List<Id>();
        List<Work_Order__c> needTask = new List<Work_Order__c>();

        for (Work_Order__c wo : insertedOrders) {
            Boolean isNew = String.isBlank(wo.Status__c) || wo.Status__c == 'New';
            Boolean noTechnician = wo.Technician__c == null;

            if (!(isNew && noTechnician)) {
                continue;
            }

            Boolean hasCoordinates = wo.Service_Location__Latitude__s != null
                && wo.Service_Location__Longitude__s != null;
            Boolean hasAddress = GeocodingService.buildAddress(wo) != null;

            if (!hasCoordinates && hasAddress) {
                toGeocode.add(wo.Id);      // look the address up in the background
            } else {
                needTask.add(wo);          // no match found, or no location at all
            }
        }

        UnassignedJobTaskService.createTasks(needTask);

        if (!toGeocode.isEmpty()) {
            System.enqueueJob(new GeocodeAndAssignQueueable(toGeocode));
        }
    }
}