Impact Lab 0.11.0 - Meta Quest 3 APK (com.evan.impactlab.quest)

The APK is 122 MB (128.0 million bytes), more than a single file can be in this repository, so it is split in two parts.
Join them (any OS with a shell):
    cat ImpactLab-Quest3.apk.part00 ImpactLab-Quest3.apk.part01 > ImpactLab-Quest3.apk
Windows (cmd):
    copy /b ImpactLab-Quest3.apk.part00 + ImpactLab-Quest3.apk.part01 ImpactLab-Quest3.apk
Check:  SHA-256 of the joined file = 22f65d658b9061b17ea8e1012f2b8a944a06fc3421de4a90b2edcf87c4f8f0d8

Install: turn on developer mode on the headset, then
    adb install -r ImpactLab-Quest3.apk        (or drag it onto the headset in Meta Quest Developer Hub)
Start it from Library > Unknown Sources.

NOT TESTED ON A HEADSET. See docs/BUILD_QUEST.md and docs/TEST_RESULTS.md.
