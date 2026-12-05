# SlamVision for Roku (sideload app)

SceneGraph source for the SlamVision Roku app (v1.6). Package it for the Roku Developer installer:

    cd roku && zip -qr -X -D ../slamvision-roku.zip manifest source components images fonts

v1.6 adds: WATCH LATER (3rd On Demand tab, + WATCH LATER on a title), starter searches above the results, and a "new version" notice.

v1.5 added:
- **SEARCH…** as the 2nd On Demand tab: keyboard (voice works), poster results, seasons / episodes, PLAY. Watch only.
- **BACK on live TV** opens one menu: ON DEMAND (picked first) · SEARCH · KEEP WATCHING · LEAVE.
