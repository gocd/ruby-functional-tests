HtmlReportArtifacts
===================

Setup of contexts
* Secure Configuration - setup
* Login as "admin" - setup
* Using pipeline "pipeline-with-html-report" - setup
* With "1" live agents - setup
* Capture go state "HtmlReportArtifacts" - setup

HtmlReportArtifacts
-------------------

tags: artifacts, security

* With material "git" of type "git" for pipeline "pipeline-with-html-report"
* Commit file "html-report" to directory "reports"
* On Swift Dashboard Page
* Looking at pipeline "pipeline-with-html-report" - On Swift Dashboard page
* Trigger pipeline - On Swift Dashboard page
* Verify stage "defaultStage" is "Passed" with pipeline label "1" - On Swift Dashboard page

Reports can use scripts and other artifacts, both within a tab and when opened directly

* On Job details page of pipeline "pipeline-with-html-report" counter "1" stage "defaultStage" counter "1" job "defaultJob"
* Verify entire report is visible in tab "Report"
* Verify report is rendered in tab "Report"
* Open artifact "index.html" in directory "html-report" - On Job details page
* Verify report is rendered

Pages cannot access GoCD as the user viewing them

* On Job details page of pipeline "pipeline-with-html-report" counter "1" stage "defaultStage" counter "1" job "defaultJob"
* Verify page in tab "AccessGoCD" cannot access GoCD
* Open artifact "access-gocd.html" in directory "html-report" - On Job details page
* Verify page cannot access GoCD

Teardown of contexts
____________________
* Capture go state "HtmlReportArtifacts" - teardown
* With "1" live agents - teardown
* Logout - from any page
