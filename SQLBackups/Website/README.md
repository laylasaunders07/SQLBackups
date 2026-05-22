---
author: Layla Saunders
operator: Layla Saunders
title: SQL Offline Backups
---

# SQL Offline Backups

# add a new database

*if you have created a new SQL database you will need to add it to the backup service for it to be backed up offline. here is how to do that*

- *find the server name (eg: `xxx.database.windows.net`) and database name (eg: `xxxdatabase`) and put them in the json at the top of SQLBackups/script/script.ps1 following the format of the existing entries.*

- *add those details to SQLBackups/website/master.json (optional but recommended, see below) in the style of servername-databasename excluding ".database.windows.net" (eg: `xxx-xxxdatabase`) following the format of the existing entries.*

- *on the machine running the script (****cannot*** *do this from your machine and copy over!!) open powershell and run `$cred = Get-Credential` a popup will appear, insert a valid sql username (we tend to use xxx) and a password for the database.*

- *if you have not already, create that sql account with the username and password you used in the previous step using the following commands in ssms.*

  - *\-- Create login (master DB)*

*CREATE LOGIN xxx WITH PASSWORD = \'YourNichePassword!123\';*

*GO*

- *USE YourDatabase;*

*GO*

- *CREATE USER xxx FOR LOGIN xxx;*

*GO*

- *\-- Required permissions*

*ALTER ROLE db_datareader ADD MEMBER xxx;*

*GO*

- *GRANT VIEW DEFINITION TO xxx;*

*GO*

- *\-- Required for external tables / sequences / some metadata*

*GRANT SELECT ON SCHEMA::dbo TO xxx;*

*GO*

- *then still in powershell run `$cred | Export-Clixml "C:``\``SQLBackups``\``Auth``\``xxx-xxxdatabase.xml"` but replace C:\\SQLBackups with the path to the SQLBackups folder (check line 30 of the script for the root variable if unsure `$root = "C:``\``SQLBackups"`) and replace xxx-xxxdatabase.xml with whatever you put in step 2.*

- *check your work! comment out the other databases in script.ps1 and manually run the script by opening task scheduler and clicking run in the right sidebar. visiting the website your new database should appear and the export started column should go green, then depending on the size soon after the export complete column should go green. the final column will stay yellow, this is fine. see the section on reading the website for more on that. if it doesn\'t work check through the steps and the troubleshooting section! the logs are (hopefully) useful.*

# remove an old database

*if you have removed a database its best practice to remove it from here as well. while the script can handle failures it may cause issues when someone checks the site and is concerned over the failure and doesn\'t know the database was removed (and didn\'t check the troubleshooting section here!)*

- *log on to the server and open the script at SQLBackups/script/script.ps1 at the top remove the server from the list. if it is the last one in the list remove the comma from the one above it to keep the script valid.*

- *open the json at SQLBackups/website/master.json and remove it from this, again if its the last one remove the comma from the one above.*

- *navigate to SQLBackups/auth and find the xml file named after the database you want to remove (in the format of servername-databasename.xml excluding ".database.windows.net" (eg: `xxx-xxxdatabase.xml`) and move that xml into the SQLBackups/Auth/Removed folder (don\'t delete)*

- *thats it! if it still appears on the site but purple after the next backup check you removed it from master.json and if it doesnt appear until it is ran and when it runs it fails then check the script.*

# how to read the website

*there is a website that tracks the progress of the sql backups, its hosted on [[192.168.1.10/backups](http://192.168.1.10/backups)]{.underline}.*

### date bit

*at the top of the page there is a date selector, this allows you to check what happened with previous backups, even ones that have been removed in compliance with the retention settings (see behavior) click the dropdown and select any run (or edit the end of the url in the format `?run=2026-05-16`)*

### logs bit

*this is just the logs. they are all timed and color coded. purple are logs from the script (that i wrote) green are logs from sqlpackage and red are errors from sqlpackage. these are all stored in the SQLBackups/Website/Runs/\[yyyy-mm-dd\]/script.log and are encoded on the website for readability but if you hate color you can view the black and white one at that file path! there is also [[fullscreen logs](https://victoriaforms.atlassian.net/wiki/spaces/VFEFS/pages/3852173317/SQL+Offline+Backups)]{.underline} see slightly lower down.*

### table bit

*at the bottom of the page there is the main table, it has four columns; database, export started, export complete, and removed.*

*database: this one lists the database in the format \[servername-database\], if a database is in the master.json file it will appear before it has been seen by the script. if the database is only in the script it wont appear until the loop gets to it. this is purely a visual difference.*

*export started: this field will appear purple when it hasn\'t been seen by the loop yet, orange when it is currently in progress, and green when it is done. when it is green it will have a date and time for when it was marked done. if it fails it will appear red, see troubleshooting for details.*

*export complete: same story - purple when its not seen orange currently in progress green with date done and red failed. the difference between these two values should not be considered the time it took to save the database, this is instead printed in the logs (although the difference is minute and in most cases doesn\'t matter).*

*removed: this field means the backup has been deleted. the latest run should never have this go green, so it is expected for it to be yellow / incomplete, nothing to worry about. when it is green it means the cycle has completed, check back a few runs to see one that is green.*

### fullscreen logs

*at the top of the page there was a button for fullscreen logs. this will open a new page with the logs in full screen! this section will explain the toolbar left to right.*

*date bit: this is just like on the dashboard page, it lets you choose what date you want to view logs for. it is the day the log started so if it starts on 2026-05-16 and lasts 50 hours it will all be logged under 2026-05-16.*

*back to dashboard view: takes you back to the dashboard (the last page with the table and stuff)*

*snap to bottom: self explanatory; takes you to the bottom of the page.*

*refresh: checks for any new logs, this page doesnt update automatically like the logs on the dashboard do, its more designed for checking errors after its done than a live view.*

*jump to timestamp: type in a full or partial timestamp, the page will jump to that time (if it exists) and highlight the entry. if there are multiple at that timestamp you can use the arrows to the right to traverse between them and there will be a number 2/7 to say what number is highlighted of how many matching results there are.*

*filters (all, sql errors, sql actions, script logs): remember the colors from earlier? now you can filter to only one! if you want to check if there was any errors filter to just sql errors (red).*

*search logs: put in a search term and only things matching the search term will appear. this differs from jump to timestamp as you cannot see the ones on either side. useful for finding the timestamp of a failed database to then use the timestamp in jump to timestamp. remember to check the ones search may hide as not all logs include the database name!*

# behavior

*this covers the expected behavior, if you don\'t see this check the troubleshooting section.*

*every saturday at 1am windows task scheduler will automatically run the script.ps1 powershell file.*

*this will loop through all the databases configured at the top one by one, authenticate using sql authentication with the respective file in SQLBackups/Auth.*

*once it connects it will mark down the time in SQLBackups/Website/Runs/yyyy-mm-dd/status.json (which will appear in the export started field on the website) and it will begin exporting the database to a .bacpac file under SQLBackups/Backups/yyyy-mm-dd*

*once that backup is complete it will mark down the time in the status.json again (which will appear under export complete on the website) and move on to the next database*

*repeat for all the databases configured in script.ps1*

*if a database takes over 12 hours to export it will mark it as failed and move on to the next (see troubleshooting)*

*if a database fails to authenticate it will mark it as failed and move on to the next (see troubleshooting)*

*once all databases are complete (or failed) it will create a "safe" list of folders including only the last four runs.*

*it will then check the SQLBackups/Backups folder, if it finds a folder that doesn\'t match those safe folders it will remove it, so for example on 2026-05-16 2026-04-18 will be removed. this automatically flushes disk space without ever being without a backup.*

*it will then update the SQLBackups/Website/Runs/yyyy-mm-dd/status.json (yyyy-mm-dd in this case being from any folder removed for example /2026-04-18/) to have the removed column marked as "removed" (which will make the field green on the website)*

*when it is complete it will say that it will see you next week, the timestamp for this message can be used as the time the program ended.*

# troubleshooting

### help!! i need to stop the program!

*to stop the script from running, open task scheduler and click task scheduler in the left sidebar then click backups from the list then click end task in the right sidebar and confirm in the popup. then optionally open task manager and manually quit sqlpackage (not needed unless troubleshooting).*

### export started and export complete both failed for some not all dbs

*this is usually caused by SQL authentication, check the past runs to see if they failed too, if they did you may need to update the password (see steps 3 & 4 from the add a new database section) if they were successful until recently the password may have been changed in azure, create a test user and password (and authenticate it using steps 3 & 4 from the add a new database section) and see if that works. if its a new database check you did the steps to add it correctly, check that ".database.windows.net" has been removed from the xml filename.*

### export started and export complete both failed for ALL dbs

*did you change the machine or user account it was running under? you will likely have to generate an xml (see steps 3 & 4 from the add a new database section) again for every single database... sorry...*

### export started successful export complete failed

*check the logs - it will likely either be that the file got locked part way through export, in this case open task manager and quit sqlpackage then run the script again (safe to do so without deleting past outputs).*

*it could also be that network was interrupted, the server was busy or restarted or changed or ~~authentication expired part way through~~ (now not applicable unless we switch back to oauth authentication).*

### removed is incomplete (yellow)

*if this is on the backup that just ran - it is nothing to worry about. removed refers to the retention period, check back 4 runs ago using the dropdown in the top left, those ones should be removed.*

*if this is on the one 4 runs ago but not the one 5 runs ago - has the backup for this week finished yet? check if the last thing in the console is "see you next week" if it is not then wait for this backup to finish and check back after.*

*if this is on several from 4+ runs ago - check if the console is logging the removals, check if how many folders it finds matches how many folders are in the SQLBackups/Backups folder. if there are any other random folders in there or folders are named incorrectly (should all be yyyy-mm-dd) that could cause issues (although shouldn\'t, normally those folders would just be deleted anyway). also check the computers date and time settings are correct (and that they have been correct - check the dates that the websites says the backups ran against when they would have ran in real life.*

*if you just want to clear manually - just delete the respective folders from the SQLBackups/Backups folder, for example to delete 16th may 2026 remove the 2026-05-16 folder. do not remove the entry from runs.json or the folder inside SQLBackups/Website!! these are intended to stay to keep the data accessible from the website even after the main backup is gone. they take up barely any space.*

### cant find a configuration option

*all config options are in the SQLBackups/Script/script.ps1 file. the main ones (that are recommended to be changed) are at the top of the file in the config section. the others use command+f to search for the property, make sure caps sensitivity is turned off.*

### the task doesn\'t end in task scheduler

*many such cases. on windows 8 it doesn\'t get marked as done for whatever reason sometimes... it doesn\'t matter as the task is set to kill the old process a day before the new one is set to run.*

### process cannot access bacpac file

*if you get an error like this "The process cannot access the file \'E:\\SQLBackups\\Backups\\2026-05-16\\vf-sql-uk-Barnsley.bacpac\' because it is being used by another process." force quit sqlpackage from the task manager and run again, this happens randomly when you run the backup over an existing one, alternate fix to this is to delete the old bacpac files first, or just dont try to run multiple backups into one folder...*

### could not export schema and data from database

*this one is currently unsolved, we had this error occur on a big database (efscoreus). the full error is "Error exporting database:Could not export schema and data from database. (One or more errors occurred. (Object reference not set to an instance of an object.))" and it occurs after all/most of the tables are done. it has only happened once in testing and sorted itself out when we re ran it. if you see this i would ignore it until the next week and see if it does it again, if it does investigate further.*

### website cannot access any files - logs status json etc

*may show error "404 - File or directory not found." check if the website is running from the /website directory not /sqlpackage or /runs etc. check that if your using iis the file paths use ./ and if your using live server the paths use just / (this only applies to the begining of the path, so /runs/\${month}/script.log would become ./runs/\${month}/script.log* ***not*** *./runs./\${month}./script.log. (month is legacy code from when we backed up monthly. see the note)*

### a transport-level error has occurred when receiving results from the server

*this error happens when the host machine is locked or disconnected from the network. the full error is "A transport-level error has occurred when receiving results from the server. (provider: TCP Provider, error: 0 - An existing connection was forcibly closed by the remote host.)" to fix this dont lock whatever machine your running the script on... its that simple!*

### network related or instance spesific error server was not found or not accessible

*the full error is "A network-related or instance-specific error occurred while establishing a connection to SQL Server. The server was not found or was not accessible. Verify that the instance name is correct and that SQL Server is configured to allow remote connections. (provider: TCP Provider, error: 0 - The wait operation timed out.)" this error happens on very large databases, its safe to ignore although if it never completes you may need to consider increasing the the amount of time before the program will end itself (in the config section - \$timeoutSeconds)*

### starting export for db in purple then stops no green text

*your sqlpackage path is probably wrong, set it in the config section - \$sqlPackagePath*

### export failed but says successfully exported in logs

*check directly below that bit in purple, does it say "timeout: x exceeded limit" directly after the success message and time taken in the logs? this is a limitation of the way sqlpackage decides its been successful, because there is a bacpac file and its told to stop adding to it it decides it must have completed successfully, it has not.*

### databases don\'t appear on the server until after their backup has started

*databases should show up before the backup starts in purple. if there is no purple databases ever check SQLBackups/Website/runs.json if it is empty add all the databases. also check the end of the file, the last database should not have a comma, all the others should. check the file with a json validator as this can cause silent failures if it is wrong.*

### backup service does not run when it is scheduled to

*try starting manually in task scheduler, if starting manually and clicking refresh it goes from running to ready then it is crashing immediately. check the script is valid, check the list of servers does not have a comma after the last item but does after the ones before. i cant give the exact answer for this as it could be any number of things but you can rule out anything azure or sql authentication related as this would not cause a fatal error, it is likely to be syntax issues in the script.ps1 file so start there.*

# what do the files do?

*a typical file structure would be*

*SQLBackups*

*-/Auth*

*\--servername-databasename.xml*

*-/Backups*

*\--/yyyy-mm-dd*

*\-\--servername-databasename.bacpac*

*-/Script*

*\--script.ps1*

*-/Website*

*\--/Runs*

*\-\--/yyyy-mm-dd*

*\-\-\--script.log*

*\-\-\--status.json*

*\-\--runs.json*

*\--index.html*

*\--logs.html*

*\--master.json*

*\--README.txt*

### /Auth/servername-databasename.xml

*this is an encrypted file that is generated by windows and can only be decrypted on the system and user account it was made under. this is used to authenticate the sql user securely without having the username and password in plaintext. the username can be viewed in plaintext, it is typically set to xxx. there will be as many of these files as there are databases, the system supports multiple databases on the same server. each file is named after its server and database to be called dynamically in the script.*

### /Backups/yyyy-mm-dd/servername-databasename.bacpac

*this is the actual backup. there will again be as many of these files as there are databases. and there will be as many folders as your retention period is set to (see config). these files can be restored to recover the database. they are named after their server and database./Script/script.ps1*

*/Script/Script.ps1*

*this is the main bit! its the script that task scheduler runs every week. it connects all the different bits together and is where all the configuration is done. it is too complex to explain entirely here but if interested there are comments in the file itself that explain what it does.*

### /Website/Runs/yyyy-mm-dd/script.log

*this is the log file. it is consolidated from the sqlpackage logs and errors, and my script logs and errors. it is encoded in the format `date time|purple/green/red|script/sqlpackage|log text` the date time bit is the date and time of the log (obvious). the color is the type - purple is my script logs green is sqlpackage logs red is sqlpackage errors. script/sqlpackage is who generated the log. log text is what the log actually says - for example "starting export for xyz". these are best read on the website where it will display them in the color selected with the date time slightly darker and the script/sqlpackage bold. this makes it easier to comprehend than just reading it in notepad (trust me).*

### /Website/Runs/yyyy-mm-dd/status.json

*this is the json file that tracks the status of the backups for the run day in which folder its inside. it contains the export started, export completed, and cleared from local headers. these get updated in real time by the script.*

### /Website/Runs/runs.json

*this is a list of every run that has had a backup, it is updated by the script and never needed to be manually changed. it powers the list of runs in the dropdown of the website, although manually adjusting the url works without this file - editing `?month=2026-05-16` at the end of the url. (its month for stupid legacy reasons because i didn\'t change it.) whatever the top entry into this file is will be the page that loads if you do not include a ? bit.*

### /Website/index.html

*this is the template for the website. it auto populates all its information, so no need to ever edit this, unless changing core functionality. again this would be too long to explain entirely here, so there are comments to help you if you would like to understand this file.*

### /Website/logs.html

*this is the template for the full screen logs page on the website. it auto populates all its information, so no need to ever edit this, unless changing core functionality. again again this would be too long to explain entirely here, so there are comments for this one also*

### /Website/master.json

*this is a master list of all the databases that will appear on the website. if a database is included on this list it will show up on the website before its backup has ran. there is technically no functionality reason for this file as the script supports unknown databases, its all visual. but it does make debugging easier to show the databases on the website before they have been seen by the script, so its recommended to update this when updating the list in the script configuration.*

### /Website/README.txt

*this document! i put a local copy here just in case.*

# setup

*note - if you are adding a new database to the system at the same time, please follow the instructions at the beginning of this page to add the new database after these setup instructions!!*

### prerequisites

- *run these commands in powershell:*

  - *winget install Microsoft.SqlPackage*

  - *~~winget install Microsoft.AzureCLI~~no longer required*

<!-- -->

- *copy the SQLBackup folder to the root of the drive you will save backups to*

### set up automation

- *open task scheduler*

- *click create basic task*

- *give it a name (i have been using "Backups")*

- *set trigger to be weekly*

- *on the next page, select saturday & to recur every 1 week, choose start to be next saturday at 1am.*\
  *(note - this can be customized to your liking. we chose saturday so it would run over saturday & sunday but you can pick any day or multiple days, just be aware there is potential for it to take longer than the regular time, if two databases fail that is +24 hours (12 hours wait before giving up each) so be careful making it run more than twice every week. also even if you know it wont take longer than a day doing multiple in the same day will overwrite the old one, so* ***be careful!*** *but if you want it to be bi-weekly or monthly or anything else this is where to set that!!)*\
  *~~(~~ ~~note - this alone cannot increase the frequency at which it runs, it will overwrite old backups and break how the website displays data if you have it run multiple times per month, script changes would instead be necessary.~~* ***now inacurate, see the above note instead.****)*

- *for action choose start a program*

- *on the next page make the path to your program the path to powershell.exe NOT powershell_ise.exe! (example: `C:``\``Windows``\``System32``\``WindowsPowerShell``\``v1.0``\``powershell.exe`) and set arguments to be: `-ExecutionPolicy Bypass -File "C:``\``SQLBackups``\``Script``\``Script.ps1` replacing the file path with the path you moved it to in the prerequisites step (likely the D drive)*

- *click done and make sure the automation is enabled*

- *click properties in the right sidebar then under the general tab change it to run whether the user is logged in or not, then on the settings tab change "stop the task if it runs longer than" to 6 days (or one day before your task will run again), click ok and enter the user account password. the stop the task setting is required on windows 8 but recommended on newer versions. win 8 fails to end the task after its finished so it will be "running" indefinitely until its ended manually or by the stop the task setting. on newer versions the program ending will trigger the task ending.*

### set up authentication

- *open the /Auth folder (inside the SQLBackups folder that you just copied) if there are already xml files in there it means you copied the folder from a working system*

- *copy those xml files into a new folder inside that auth folder named after the pc and user account the previous system ran under (for example /Laptop-G95-Layla) - as these files are machine and user account specific this saves regenerating them if the system is ever moved back*

- *you will now need to generate all of these files again for the new system. open powershell and run the following*

  - *`$cred = Get-Credential`*

  - *a popup will appear, enter the sql username for the backup system (we tend to use xxx - this is not encrypted so if unsure check what username the previous system was running under by opening the xml for that server in the folder you just made!) and enter the password for that sql user account*

  - *`$cred | Export-Clixml "C:``\``SQLBackups``\``Auth``\``xxx-xxxdatabase.xml"`*

  - *replace the file path in there with the path you copied the folder to in the prerequisites step. replace the file name with the name of the server and database in the format servername-databasename excluding ".database.windows.net" (eg: `xxx-xxxdatabase`)*

  - *repeat for all databases*

  - *note - you have to create a separate file even if the database is running on the same server, yes i know this is kind of a design flaw... if there\'s a lot of databases consider using power-rename in microsoft powertoys to speed up the process*

### configure the system

- *there is a whole section on configuration coming up, but these are the necessary configurations for the system to actually function. make sure these are set correctly*

- *root*

- *sqlpackagepath*

### set up the website

- *install and open IIS*

- *create a new app pool, set it to no managed code, name it "Backups"*

- *right click on the default website and add an application, name it "Backups and set the app pool to the one we just created, set the folder to the SQLBackups/Website folder*

- *you can now view the website on the local network! go to \[ip\]/backups to view it*

### test the system!

- *create four empty folders in /Backups named after past saturdays to test retention (so i could name them 2026-01-02, 2026-01-09, 2026-01-16, 2026-01-23 - feel free to use those filenames)*

- *open task scheduler*

- *make sure "Backups" (or whatever name you set) is selected*

- *click run in the right sidebar*

- *navigate to the website and check that all finish successfully*

- *navigate to the /Backups folder and check that the empty folder you made earlier is gone and that there is a new folder named after the current run (yyyy-mm-dd) is there, and that this new folder contains bacpac files for all databases*

- *make sure logs are outputting to the website*

- *check back on the website after the next scheduled run date to make sure task scheduler is actually running it, after this you should be able to set and forget! it will happily run in the background*

### update this document

- *if you change the system that it runs on, the website link will likely change. if it does please update it near the top of this document under the heading "how to read the website"*

# config

### \$servers

*this is the list of databases. it includes the values "server" and "database". this is used to generate the name of the /Backups/yyyy-mm-dd/xyz.bacpac file and to decide what /Auth/xyz.xml file to use to authenticate and to match the server to one in the /Website/master.json file and to create an entry to /Website/Runs/yyyy-mm-dd/status.json for the server. when adding a server to this include the database.windows.net in the server name.*

### \$root

*this is where the main folder is. it will typically be at the root of the D drive. `D:``\``SQLBackups` but you can safely change this without updating anything else if you move it inside a folder or rename the folder, for example: `D:``\``Backups``\``SQL`.*

### \$sqlPackagePath

*where sql package is installed. usually it will be in the winget folder on the C drive but on the current system it is in a different place because winget is not supported by windows 8. this does not need to be under the \$root folder.*

### \$timeoutseconds

*how long it will wait to finish a database before deciding it probably failed. by default this is 12 hours. increase this if there is a bigger database that takes longer than 12 hours to export, reduce this if the export is going to run over into the next weeks export due to many failures timing out, ~~although unless many new databases are added and a lot of them fail this should n~~~~ot be an issue. at the current \~60 databases even if every single database failed and took 12 hours to time out it would only go into the next month in febuary, and in that scenario there would be bigger problems.~~ no longer true as we are doing weekly backups now, but still very unlikely for this to become an issue.*

### \$keepRuns

*this controls the retention, it is by default set to `$keepRuns = 0..27` at this value it will keep the last 28 days (today = 0 yesterday = 1) feel free to increase this if you want more history or decrease if you want more storage space. as it is currently it only runs every 7 days so you wont end up with 28 copies of the same backup. this system keeps about a month. if you want to change that to keep only the most recent one set it to about 5 as sometimes the backup doesnt finish in one day so setting to 1 might clear the backup you just made leaving you with no backup at all! 5 is more safe as if it takes a few days it is still safe.*\
***important* *note: after changing from monthly to weekly backups, the system now keeps the latest month of runs rather than 4 months of backups. this means retention is now approximately 4 weeks instead of 4 months unless the cleanup logic is adjusted.***

### \$websiteRoot

*this is the folder that contains the next three. not recommended to be changed, it uses root so should be no need to edit at all.*

### \$websitedir

*this is the folder that contains the next two. not recommended to be changed, it uses websiteroot so no need to edit even if that changes.*

### \$logmainfile

*this is where the logs go. not recommended to be changed, it needs to be somewhere in the website folder so its in scope to be read by the website. it is in the individual run folders to make it possible to switch back to previous runs log files. this is hard coded in the website so if you change it here it would need to be changed there as well.*

### \$statusfile

*this is the file that stores the status of the currently running backup. not recommended to be changed, it is used in the website so if you do change it it would need to be changed there too.*

### \$runsfile

*this is the file that stores the list of what runs have a backup. not recommended to be changed, it is only used by the website to power the drop down menu to decide what runs to show, and to decide what run to open when first loading the site, but if you do change it update the hard coded path on the website too.*

### \$backupdir

*this is the folder the backups are saved into. not recommended to be changed, it uses root so no need to configure this when changing root location.*
