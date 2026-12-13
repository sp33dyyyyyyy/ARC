Impact Lab 0.7.0 - Meta Quest 3 APK (com.evan.impactlab.quest)

The APK is 127.9 MB, more than a single file can be in this repository, so it is split in two parts.
Join them (any OS with a shell):
    cat ImpactLab-Quest3.apk.part00 ImpactLab-Quest3.apk.part01 > ImpactLab-Quest3.apk
Windows (cmd):
    copy /b ImpactLab-Quest3.apk.part00 + ImpactLab-Quest3.apk.part01 ImpactLab-Quest3.apk
Check:  SHA-256 of the joined file = 497f5f942da2dec582ccc75a4486d5aa95362cfaf9f098dc92d65731c2825cd2

Install: turn on developer mode on the headset, then
    adb install -r ImpactLab-Quest3.apk        (or drag it onto the headset in Meta Quest Developer Hub)
Start it from Library > Unknown Sources.

NOT TESTED ON A HEADSET. See docs/BUILD_QUEST.md and docs/TEST_RESULTS.md.
