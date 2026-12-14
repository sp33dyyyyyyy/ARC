Impact Lab 0.12.3 - Meta Quest 3 APK (com.evan.impactlab.quest)

The APK is 123 MB (128.5 million bytes), more than a single file can be in this repository, so it is split in two parts.
Join them (any OS with a shell):
    cat ImpactLab-Quest3.apk.part00 ImpactLab-Quest3.apk.part01 > ImpactLab-Quest3.apk
Windows (cmd):
    copy /b ImpactLab-Quest3.apk.part00 + ImpactLab-Quest3.apk.part01 ImpactLab-Quest3.apk
Check:  SHA-256 of the joined file = e60f7be859a5a4113a513fd378ccdd9c04122f0b4e378c2c45169d2b82ff85e1

Install: turn on developer mode on the headset, then
    adb install -r ImpactLab-Quest3.apk        (or drag it onto the headset in Meta Quest Developer Hub)
Start it from Library > Unknown Sources.

NOT TESTED ON A HEADSET. See docs/BUILD_QUEST.md and docs/TEST_RESULTS.md.
