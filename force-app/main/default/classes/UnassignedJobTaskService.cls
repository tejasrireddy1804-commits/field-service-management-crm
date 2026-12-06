public with sharing class UnassignedJobTaskService {

    // Creates a "please assign manually" Task for each job
    public static void createTasks(List<Work_Order__c> jobs) {

        List<Task> tasks = new List<Task>();

        for (Work_Order__c wo : jobs) {
            // Owner must be a user (IDs starting with 005)
            Id ownerId = String.valueOf(wo.OwnerId).startsWith('005')
                ? wo.OwnerId : UserInfo.getUserId();

            Boolean urgent = wo.Priority__c == 'High'
                || wo.Priority__c == 'Emergency';

            tasks.add(new Task(
                Subject = 'Assign technician manually: ' + wo.Name,
                Description = 'No technician could be assigned automatically '
                    + '(no match, no capacity, or the address could not be found).',
                WhatId = wo.Id,
                OwnerId = ownerId,
                ActivityDate = Date.today(),
                Priority = urgent ? 'High' : 'Normal',
                Status = 'Not Started'
            ));
        }

        if (!tasks.isEmpty()) {
            insert tasks;
        }
    }
}