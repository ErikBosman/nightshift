%title Windows event logs
%about following an intruder through Windows event logs
%group forensics
%let t0 = epoch 31h
%let ws = WS-@{int 100 499}
%let wip = ip
%let ev = int 180000 460000
%let lid = 0x@{hex 7}
%log odd logins with @{da}
%cd ~/cases/@{org}/evtx
$ cd cases/@{org}/evtx && ls -lh */Security.evtx
-rw-r-----. 1 @{me} @{me} @{int 60 128}M @{ago 5h %b %e %H:%M} DC01/Security.evtx
-rw-r-----. 1 @{me} @{me} @{int 60 128}M @{ago 5h %b %e %H:%M} FS01/Security.evtx
-rw-r-----. 1 @{me} @{me} @{int 20 59}M @{ago 5h %b %e %H:%M} @{ws}/Security.evtx
$ hayabusa csv-timeline -d . -o timeline.csv -p super-verbose -q --no-wizard
Start time: @{now %Y/%m/%d %H:%M}

Total event log files: @{int 90 300}
Total file size: @{int 400 900}.@{int 1 9} MB

Loading detection rules. Please wait.
%wait 3 6
%bar 38 [@{blocks}] @{pct}%  scanning...

Events with hits / Total events: @{int 2000 9000} / @{ev}
Total | Unique detections: @{int 2000 9000} | 44
@{red Total | Unique critical detections: 3 (0.05%) | 2 (4.55%)}
@{yellow Total | Unique high detections: 41 (0.71%) | 9 (20.45%)}
Total | Unique medium detections: @{int 200 700} | 14 (31.82%)
Saved file: timeline.csv
$ csvgrep -c Level -r 'crit|high' timeline.csv | csvcut -c Timestamp,Computer,RuleTitle | csvlook --max-column-width 46 | head -20
| Timestamp           | Computer | RuleTitle                                      |
| ------------------- | -------- | ---------------------------------------------- |
| @{at t0 0 %Y-%m-%d %H:%M:%S} | @{ws}   | Suspicious Service Path                        |
| @{at t0 312 %Y-%m-%d %H:%M:%S} | @{ws}   | LSASS Access From Unusual Process              |
| @{at t0 904 %Y-%m-%d %H:%M:%S} | DC01     | Pass the Hash Activity                         |
| @{at t0 911 %Y-%m-%d %H:%M:%S} | FS01     | Pass the Hash Activity                         |
| @{at t0 1380 %Y-%m-%d %H:%M:%S} | FS01     | Remote Service Creation                        |
| @{at t0 1391 %Y-%m-%d %H:%M:%S} | FS01     | Shadow Copies Deletion                         |
| @{at t0 1402 %Y-%m-%d %H:%M:%S} | FS01     | Security Event Log Cleared                     |
%thought shadow copies deleted. that is what they do right before encrypting. but nothing got encrypted?
$ evtx_dump -o jsonl DC01/Security.evtx | jq -c 'select(.Event.System.EventID==4624) | .Event | {t: .System.TimeCreated["#attributes"].SystemTime[:19], u: .EventData.TargetUserName, lt: .EventData.LogonType, ip: .EventData.IpAddress, p: .EventData.AuthenticationPackageName}' | grep '@{da}' | tail -6
%wait 12 22
{"t":"@{at t0 -86000 %Y-%m-%dT%H:%M:%S}","u":"@{da}","lt":10,"ip":"@{net}.14","p":"Negotiate"}
{"t":"@{at t0 -80100 %Y-%m-%dT%H:%M:%S}","u":"@{da}","lt":3,"ip":"@{net}.14","p":"Kerberos"}
{"t":"@{at t0 904 %Y-%m-%dT%H:%M:%S}","u":"@{da}","lt":3,"ip":"@{red @{wip}}","p":"NTLM"}
{"t":"@{at t0 911 %Y-%m-%dT%H:%M:%S}","u":"@{da}","lt":3,"ip":"@{red @{wip}}","p":"NTLM"}
{"t":"@{at t0 1377 %Y-%m-%dT%H:%M:%S}","u":"@{da}","lt":3,"ip":"@{red @{wip}}","p":"NTLM"}
%thought admin always comes from .14 with kerberos. suddenly ntlm from a workstation
$ evtx_dump -o jsonl @{ws}/Security.evtx | jq -c 'select(.Event.System.EventID==4688) | .Event.EventData | [.NewProcessName, .CommandLine, .ParentProcessName]' | tail -9
%wait 7 14
["C:\\Windows\\System32\\whoami.exe","whoami /all","C:\\Windows\\System32\\cmd.exe"]
["C:\\Windows\\System32\\nltest.exe","nltest /dclist:","C:\\Windows\\System32\\cmd.exe"]
["C:\\Windows\\System32\\net.exe","net group \"Domain Admins\" /domain","C:\\Windows\\System32\\cmd.exe"]
["C:\\Windows\\System32\\quser.exe","quser","C:\\Windows\\System32\\cmd.exe"]
["C:\\ProgramData\\oem\\upd.exe","upd.exe -s","C:\\Windows\\System32\\services.exe"]
["C:\\Windows\\System32\\net.exe","net view \\\\FS01","C:\\ProgramData\\oem\\upd.exe"]
["C:\\Windows\\System32\\cmd.exe","cmd /c dir \\\\FS01\\Finance","C:\\ProgramData\\oem\\upd.exe"]
%thought looks around first, by hand. then upd.exe
$ evtx_dump -o jsonl @{ws}/'Microsoft-Windows-TerminalServices-RemoteConnectionManager%4Operational.evtx' | jq -r 'select(.Event.System.EventID==1149) | [.Event.System.TimeCreated["#attributes"].SystemTime[:19], .Event.UserData.EventXML.Param1, .Event.UserData.EventXML.Param3] | @tsv' | tail -4
%wait 2 4
@{at t0 -610000 %Y-%m-%dT%H:%M:%S}	@{u9}	@{net}.14
@{at t0 -2400 %Y-%m-%dT%H:%M:%S}	@{u9}	@{red @{evil}}
@{at t0 -1100 %Y-%m-%dT%H:%M:%S}	@{u9}	@{red @{evil}}
%thought rdp straight from the internet. a port forward?
$ evtx_dump -o jsonl @{ws}/Security.evtx | jq -r 'select(.Event.System.EventID==4625) | .Event.EventData | [.TargetUserName, .IpAddress] | @tsv' | sort | uniq -c | sort -rn | head -5
%wait 7 14
   @{int 4000 9000} administrator	@{evil}
    @{int 700 990} admin	@{evil}
    @{int 100 390} @{u9}	@{evil}
     @{int 40 90} test	@{evil}
      2 @{u9}	@{net}.14
$ evtx_dump -o jsonl FS01/System.evtx | jq -c 'select(.Event.System.EventID==7045) | .Event.EventData | {ServiceName, ImagePath, AccountName}' | tail -2
%wait 3 6
{"ServiceName":"OemUpdate","ImagePath":"C:\\ProgramData\\oem\\upd.exe -s","AccountName":"LocalSystem"}
{"ServiceName":"OemUpdate2","ImagePath":"C:\\ProgramData\\oem\\e.exe -p \\\\FS01\\Finance","AccountName":"LocalSystem"}
%thought e.exe is the encryptor, i bet. why did it not run
$ evtx_dump -o jsonl FS01/'Microsoft-Windows-Windows Defender%4Operational.evtx' | jq -r 'select(.Event.System.EventID==1117) | [.Event.System.TimeCreated["#attributes"].SystemTime[:19], .Event.EventData["Threat Name"], .Event.EventData["Action Name"], .Event.EventData.Path] | @tsv'
%wait 2 4
@{at t0 1388 %Y-%m-%dT%H:%M:%S}	Ransom:Win64/Generic	Quarantine	file:_C:\ProgramData\oem\e.exe
%thought defender took it, eleven seconds after it landed. that was the whole difference
$ evtx_dump -o jsonl DC01/Security.evtx | jq -c 'select(.Event.System.EventID | IN(4720,4728,4732,4698)) | .Event | [.System.EventID, .System.TimeCreated["#attributes"].SystemTime[:19], .EventData.TargetUserName // .EventData.TaskName]' | tail -3
%wait 12 22
[4728,"@{ago 40d %Y-%m-%dT%H:%M:%S}","Backup Operators"]
[4732,"@{at t0 1210 %Y-%m-%dT%H:%M:%S}","Remote Desktop Users"]
[4720,"@{at t0 1204 %Y-%m-%dT%H:%M:%S}","svc_print2"]
%thought an extra account for later. svc_print2
$ ssh dc-jump.@{dom} 'Disable-ADAccount svc_print2; Disable-ADAccount @{da}; Get-ADUser svc_print2 | Select -Expand Enabled'
%wait 1.5 3
False
$ ssh fw01.@{dom} "show nat | grep 3389"
%wait .6 1.4
rdr on wan proto tcp to port 33890 -> @{wip} port 3389   # temp @{first9} @{ago 160d %Y-%m-%d}
%thought "temp". a hundred and sixty days
$ ssh fw01.@{dom} "nat delete wan 33890 && commit comment 'case @{org}, open rdp'"
%wait 1 2
commit complete
%vim timeline.md
# What happened

| Time | Where | What |
| --- | --- | --- |
| @{at t0 -2400 %H:%M:%S} | @{ws} | login as @{u9} over RDP, from @{evil} |
| @{at t0 -900 %H:%M:%S} | @{ws} | looks around: whoami, nltest, net group |
| @{at t0 0 %H:%M:%S} | @{ws} | installs service OemUpdate (upd.exe) |
| @{at t0 312 %H:%M:%S} | @{ws} | reads passwords from memory, gets @{da} |
| @{at t0 904 %H:%M:%S} | DC01 | logs in as @{da} |
| @{at t0 1204 %H:%M:%S} | DC01 | creates account svc_print2 |
| @{at t0 1380 %H:%M:%S} | FS01 | installs OemUpdate2 (e.exe) |
| @{at t0 1388 %H:%M:%S} | FS01 | Defender quarantines e.exe |
| @{at t0 1391 %H:%M:%S} | FS01 | deletes shadow copies |
| @{at t0 1402 %H:%M:%S} | FS01 | clears the event log and leaves |

Start to end: about one hour. Nothing was encrypted.
%end
%notes
in through a forgotten rdp forward to @{ws}, weak password of @{u9}
domain admin hash was on that workstation. they had everything within the hour
encryptor stopped by defender on fs01. extra account svc_print2 disabled
still open: krbtgt twice, reset @{da}, rebuild @{ws}, was finance copied?
%end
%shownotes
