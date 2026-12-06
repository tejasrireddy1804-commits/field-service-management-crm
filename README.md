# Field Service Management CRM (Salesforce)

## Problem
Service companies (AC repair, solar, plumbing) assign technicians manually and have no job visibility or customer feedback.

## Solution
A Salesforce CRM that creates work orders, assigns the nearest available skilled technician automatically, tracks the job lifecycle, and collects customer feedback.

## Features
- Custom objects: Technician, Work Order, Feedback
- Auto-assignment by skill, availability, daily capacity and distance (Apex trigger, handler, service class)
- Address geocoding with a Queueable callout and up to 3 retries
- Validation rules for the job lifecycle
- Flows: completed-date stamp, customer emails, technician status sync, feedback form (Screen Flow)
- Average technician rating and a Task for low ratings
- Lightning Web Component for a map of technicians and jobs (code included)

## Tech
Apex, SOQL, Queueable Apex, HTTP callouts, Flow Builder, Screen Flow, LWC, Salesforce DX, Git

## Testing
Apex tests with 92% coverage and an HttpCalloutMock for the geocoding callout. A Skip Notifications flag lets tests bypass the customer email flow.

## Known limitations
- Distance is a straight line, not road distance
- The free geocoding service allows about 1 request per second
- An address that cannot be matched is retried 3 times, then a Task is created for manual assignment
- The map component is not yet placed on an app page

## Future enhancements
- Dashboards and reports
- Permission sets for dispatcher and technician roles
- Lightning record page with Path


## Deploy
sf org login web --alias my-org
sf project deploy start --source-dir force-app --target-org my-org
