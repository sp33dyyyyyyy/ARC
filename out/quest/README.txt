Impact Lab 0.12.2 - Meta Quest 3 APK (com.evan.impactlab.quest)

The APK is 123 MB (128.5 million bytes), more than a single file can be in this repository, so it is split in two parts.
Join them (any OS with a shell):
    cat ImpactLab-Quest3.apk.part00 ImpactLab-Quest3.apk.part01 > ImpactLab-Quest3.apk
Windows (cmd):
    copy /b ImpactLab-Quest3.apk.part00 + ImpactLab-Quest3.apk.part01 ImpactLab-Quest3.apk
Check:  SHA-256 of the joined file = 22a18cdb4d2b2ece938be1a7c6f69f7aea198dac26c1dadc5111a8880d770125

Install: turn on developer mode on the headset, then
    adb install -r ImpactLab-Quest3.apk        (or drag it onto the headset in Meta Quest Developer Hub)
Start it from Library > Unknown Sources.

NOT TESTED ON A HEADSET. See docs/BUILD_QUEST.md and docs/TEST_RESULTS.md.
