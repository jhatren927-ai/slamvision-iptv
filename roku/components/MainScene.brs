' SlamVision main scene: boot, data loading, key routing, overlays.

sub init()
    try
        BootInit()
    catch e
        ShowBootError(e)
    end try
end sub

sub BootInit()
    m.clock = CreateObject("roTimespan")
    m.m3u = invalid
    m.guideData = invalid
    m.guideAt = 0
    m.channels = []
    m.started = false
    m.launched = false
    m.deepLink = invalid
    m.tasks = {}
    m.skewSec = 0
    m.ui = "tv"                ' tv | guide | catalog | vod | search | sdetails | svod
    m.playMode = "none"        ' none | live | vod | standby
    m.curIdx = 0
    m.curId = ""
    m.pendingIdx = -1
    m.prevIdx = -1
    m.curProg = invalid
    m.tuneToken = 0
    m.wantStart = 0
    m.errCount = 0
    m.triedOnce = false
    m.fatal = false
    m.vodFromDeepLink = false
    m.staticFrame = 0
    m.digitBuffer = ""
    m.bookmarks = invalid

    m.video = m.top.FindNode("video")
    m.static = m.top.FindNode("static")
    m.staticFrames = [m.top.FindNode("st1"), m.top.FindNode("st2"), m.top.FindNode("st3")]
    m.stLabel = m.top.FindNode("stLabel")
    m.banner = m.top.FindNode("banner")
    m.message = m.top.FindNode("message")
    m.msgTitle = m.top.FindNode("msgTitle")
    m.msgBody = m.top.FindNode("msgBody")
    m.loading = m.top.FindNode("loading")
    m.loadLabel = m.top.FindNode("loadLabel")
    m.guide = m.top.FindNode("guide")
    m.catalog = m.top.FindNode("catalog")
    m.confirm = m.top.FindNode("confirm")
    m.digits = m.top.FindNode("digits")

    ApplyFonts()
    ConfirmInit()
    GuideInit()
    CatalogInit()
    SearchInit()

    m.video.ObserveField("state", "onVideoState")
    m.video.notificationInterval = 1
    m.video.ObserveField("position", "onVideoPosition")
    m.lastBmSave = 0
    m.vodId = ""

    m.top.FindNode("bannerTimer").ObserveField("fire", "onBannerTimer")
    m.top.FindNode("flipTimer").ObserveField("fire", "onFlipTimer")
    m.top.FindNode("tuneTimer").ObserveField("fire", "onTuneTimeout")
    m.top.FindNode("msgTimer").ObserveField("fire", "onMsgTimer")
    m.top.FindNode("staticTimer").ObserveField("fire", "onStaticTimer")
    m.top.FindNode("refreshTimer").ObserveField("fire", "onRefreshTimer")
    m.top.FindNode("endTimer").ObserveField("fire", "onEndTimer")
    m.top.FindNode("digitTimer").ObserveField("fire", "onDigitTimer")
    m.top.FindNode("launchTimer").ObserveField("fire", "onLaunchTimer")

    m.top.backgroundColor = "0x0A0E18FF"
    m.top.backgroundUri = ""
    m.top.SetFocus(true)
    LoadAll()
end sub

sub ApplyFonts()
    ob = "Oswald-Bold.ttf"
    orr = "Oswald-Regular.ttf"
    SetFont("stLabel", ob, 72)
    SetFont("bNum", ob, 130)
    SetFont("bChan", ob, 42)
    SetFont("bClock", orr, 42)
    SetFont("bTitle", ob, 52)
    SetFont("bMeta", orr, 32)
    SetFont("bHint", orr, 28)
    SetFont("msgTitle", ob, 60)
    SetFont("msgBody", orr, 28)
    SetFont("loadLabel", ob, 48)
    SetFont("cLogo", ob, 44)
    SetFont("cSub", orr, 26)
    SetFont("cHint", orr, 24)
    SetFont("cTitle", ob, 44)
    SetFont("cMeta", orr, 30)
    SetFont("cDir", orr, 28)
    SetFont("cLoading", ob, 40)
    SetFont("digits", ob, 96)
    SetFont("cfTitle", ob, 48)
    SetFont("cfKeep", ob, 28)
    SetFont("cfExit", ob, 28)
    SetFont("cfOd", ob, 28)
    SetFont("cfSearch", ob, 28)
    SetFont("cfHint", orr, 24)
    rl = m.top.FindNode("rowList")
    rl.rowLabelFont = MakeFont(ob, 30)
end sub

sub SetFont(id as String, file as String, size as Integer)
    n = m.top.FindNode(id)
    if n <> invalid then n.font = MakeFont(file, size)
end sub

function ServerNow() as Integer
    return UtcNow() + m.skewSec
end function

sub ApiGet(kind as String, url as String, callback as String)
    t = CreateObject("roSGNode", "ApiTask")
    t.kind = kind
    t.url = url
    t.ObserveField("response", callback)
    m.tasks[kind] = t
    t.control = "RUN"
end sub

sub LoadAll()
    try
    m.fatal = false
    m.loadLabel.text = "TUNING IN..."
    m.loading.visible = true
    ApiGet("playlist", PlaylistUrl(), "onPlaylistResp")
    RequestGuide()
    OdRequestIndex()
    catch e
        DLog("load error: " + FormatErr(e))
        ShowBootError(e)
    end try
end sub

sub onPlaylistResp(event as Object)
    try
    res = event.GetData()
    m.tasks.Delete("playlist")
    if res = invalid then return
    if res.ok and IsArr(res.channels)
        m.m3u = res.channels
        DLog("playlist loaded: " + ToStr(res.count))
        MaybeMerge()
    else if not m.started
        ShowFatal("NO SIGNAL", "Couldn't load the channel list (" + ToStr(res.error) + "). Press OK to try again.")
    end if
    catch e
        DLog("playlist error: " + FormatErr(e))
        if not m.started then ShowFatal("NO SIGNAL", "Couldn't load the channel list. Press OK to try again.")
    end try
end sub

sub onGuideResp(event as Object)
    try
    res = event.GetData()
    m.tasks.Delete("guide")
    if res = invalid then return
    if res.ok and IsAA(res.guide)
        m.guideData = res.guide
        m.guideAt = UtcNow()
        DLog("guide loaded: " + StrI(res.guide.programs.Count()).Trim() + " programs")
        MaybeMerge()
        GuideDataChanged()
    else if not m.started
        ' allow starting from the playlist alone; mid-show will use /now
        DLog("guide failed: " + ToStr(res.error))
        MaybeMerge()
    end if
    catch e
        DLog("guide error: " + FormatErr(e))
        if not m.started then MaybeMerge()
    end try
end sub

sub MaybeMerge()
    try
    if m.m3u = invalid then return
    g = m.guideData
    if g = invalid then g = { channels: [], programs: [], windowStart: 0, windowEnd: 0 }
    m.channels = MergeLineup(m.m3u, g)
    GuideResetIndex()
    DLog("lineup: " + StrI(m.channels.Count()).Trim() + " channels")
    MaybeStart()
    catch e
        DLog("merge error: " + FormatErr(e))
        ShowFatal("NO SIGNAL", "Couldn't build the channel list. Press OK to try again.")
    end try
end sub

sub MaybeStart()
    try
    if m.started or m.m3u = invalid then return
    if m.channels.Count() = 0
        ShowFatal("NO SIGNAL", "The channel list is empty. Press OK to try again.")
        return
    end if
    m.started = true
    m.top.FindNode("refreshTimer").control = "start"
    if m.deepLink <> invalid
        HandleDeepLink(m.deepLink)
        m.deepLink = invalid
    else
        idx = ChannelIndexById(PrefGet("lastChannel", ""))
        if idx < 0 then idx = 0
        TuneIdx(idx)
        ' Live TV is the home screen. The beacon normally fires when the tape starts
        ' playing; if archive.org is slow, the screen is already usable (flip, guide),
        ' so fire it after 8 seconds to keep launch under Roku's 15-second limit (cert 3.2).
        m.top.FindNode("launchTimer").control = "start"
    end if
    catch e
        DLog("start error: " + FormatErr(e))
        ShowFatal("NO SIGNAL", "Couldn't start live TV. Press OK to try again.")
    end try
end sub

' Fetch the live guide unless a request is already running.
sub RequestGuide()
    if m.tasks["guide"] <> invalid then return
    ApiGet("guide", GuideApiUrl(), "onGuideResp")
end sub

' Like the website: refresh at most once a minute while the guide is on screen.
sub RefreshGuideIfOld(maxAgeSec as Integer)
    age = UtcNow() - m.guideAt
    if m.guideData = invalid or age >= maxAgeSec or not GuideCovers(m.guideData, ServerNow(), 7200) then RequestGuide()
end sub

sub onRefreshTimer()
    if m.tasks["playlist"] = invalid then ApiGet("playlist", PlaylistUrl(), "onPlaylistResp")
    RequestGuide()
end sub

sub onLaunchArgs()
    a = m.top.launchArgs
    if a = invalid then return
    if m.started then HandleDeepLink(a) else m.deepLink = a
end sub

sub onInputArgs()
    a = m.top.inputArgs
    if a = invalid then return
    if m.started then HandleDeepLink(a) else m.deepLink = a
end sub

sub HandleDeepLink(a as Object)
    cid = ToStr(a.contentId)
    mt = LCase(ToStr(a.mediaType))
    if mt = "live" or mt = "livefeed"
        idx = ChannelIndexByNumber(ToInt(cid))
        if idx < 0 then idx = ChannelIndexById(cid)
        if idx < 0 then idx = 0
        CloseOverlaysForTv()
        TuneIdx(idx)
        return
    end if
    ' On Demand: movie, episode, shortFormVideo, or an unknown type with a tape id
    if cid <> "" and (mt = "movie" or mt = "episode" or mt = "shortformvideo" or mt = "tvspecial" or mt = "")
        m.vodFromDeepLink = true
        PlayVodById(cid, false)
        return
    end if
    if cid <> ""
        idx = ChannelIndexByNumber(ToInt(cid))
        if idx < 0 then idx = ChannelIndexById(cid)
        if idx >= 0
            CloseOverlaysForTv()
            TuneIdx(idx)
            return
        end if
    end if
    TuneIdx(0)
end sub

sub CloseOverlaysForTv()
    if m.ui = "vod"
        m.video.control = "stop"
        m.video.enableUI = false
    end if
    if m.ui = "svod"
        m.video.control = "stop"
        m.video.enableUI = false
    end if
    m.guide.visible = false
    m.catalog.visible = false
    m.confirm.visible = false
    m.sGroup.visible = false
    m.dGroup.visible = false
    SetVideoRect(false)
    m.ui = "tv"
    m.top.SetFocus(true)
end sub

sub ShowMessage(title as String, body as String, seconds as Float)
    m.msgTitle.text = title
    m.msgBody.text = body
    m.message.visible = true
    t = m.top.FindNode("msgTimer")
    t.control = "stop"
    if seconds > 0
        t.duration = seconds
        t.control = "start"
    end if
end sub

sub HideMessage()
    m.message.visible = false
end sub

sub onMsgTimer()
    if not m.fatal then HideMessage()
end sub

sub ShowFatal(title as String, body as String)
    DLog("HALT: " + title + " - " + body)
    m.fatal = true
    m.playMode = "none"
    if m.loading <> invalid then m.loading.visible = false
    ShowStatic(false, "")
    ShowMessage(title, body, 0)
    SignalLaunched()
end sub

sub ShowBootError(e as Dynamic)
    detail = FormatErr(e)
    DLog("BOOT ERROR: " + detail)
    body = "Couldn't start the app. Press OK to try again."
    if detail <> "" then body = body + " (" + detail + ")"
    m.fatal = true
    if m.playMode = invalid then m.playMode = "none"
    if m.started = invalid then m.started = false
    if m.loadLabel <> invalid then m.loadLabel.text = "ERROR  ·  PRESS OK TO RETRY"
    if m.message <> invalid
        if m.loading <> invalid then m.loading.visible = false
        ShowMessage("NO SIGNAL", body, 0)
    else if m.loadLabel <> invalid
        if m.loading <> invalid then m.loading.visible = true
    end if
    SignalLaunched()
end sub

sub ShowStatic(on as Boolean, text as String)
    m.static.visible = on
    if text <> "" then m.stLabel.text = text
    t = m.top.FindNode("staticTimer")
    if on then t.control = "start" else t.control = "stop"
end sub

sub onStaticTimer()
    m.staticFrames[m.staticFrame].visible = false
    m.staticFrame = (m.staticFrame + 1) mod 3
    m.staticFrames[m.staticFrame].visible = true
end sub

sub SetVideoRect(pip as Boolean)
    if pip
        x = m.G.pipX : y = m.G.pipY : w = m.G.pipW : h = m.G.pipH
    else
        x = 0 : y = 0 : w = 1920 : h = 1080
    end if
    m.video.translation = [x, y]
    m.video.width = w
    m.video.height = h
    m.static.translation = [x, y]
    for each p in m.staticFrames
        p.width = w
        p.height = h
    end for
    m.stLabel.width = w
    m.stLabel.height = h
end sub

sub onLaunchTimer()
    if not m.launched then DLog("launch beacon: live screen ready, tape still buffering")
    SignalLaunched()
end sub

sub onLowMemory()
    DLog("low memory: trimming On Demand shelves")
    OdLowMemory()
end sub

sub SignalLaunched()
    if not m.launched
        m.launched = true
        m.top.signalBeacon("AppLaunchComplete")
    end if
end sub

function ChannelIndexById(id as String) as Integer
    if id = "" then return -1
    for i = 0 to m.channels.Count() - 1
        if m.channels[i].id = id then return i
    end for
    return -1
end function

function ChannelIndexByNumber(num as Integer) as Integer
    if num <= 0 then return -1
    for i = 0 to m.channels.Count() - 1
        if ToInt(m.channels[i].number) = num then return i
    end for
    return -1
end function

function CurrentChannel() as Dynamic
    if m.curIdx < 0 or m.curIdx >= m.channels.Count() then return invalid
    return m.channels[m.curIdx]
end function

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    k = LCase(key)
    DLog("key " + k + " ui=" + m.ui + " mode=" + m.playMode)

    if m.confirm.visible then return HandleConfirmKey(k)

    if m.ui = "vod"
        if k = "back"
            CloseVod()
            return true
        end if
        if k = "replay"
            InstantReplay()
            return true
        end if
        return false
    end if

    if m.ui = "catalog" then return CatalogKey(k)
    if m.ui = "search" or m.ui = "sdetails" or m.ui = "svod" then return SearchKey(k)

    if m.ui = "guide"
        if k = "up"
            GuideMove(-1, 0)
            return true
        end if
        if k = "down"
            GuideMove(1, 0)
            return true
        end if
        if k = "left"
            GuideMove(0, -1)
            return true
        end if
        if k = "right"
            GuideMove(0, 1)
            return true
        end if
        if k = "rewind"
            GuideMove(-6, 0)
            return true
        end if
        if k = "fastforward"
            GuideMove(6, 0)
            return true
        end if
        if k = "ok"
            GuideSelect()
            return true
        end if
        if k = "back"
            CloseGuide()
            return true
        end if
        if k = "options"
            CloseGuide()
            OpenCatalog()
            return true
        end if
        if k = "play"
            TogglePause()
            return true
        end if
        if k = "replay"
            InstantReplay()
            return true
        end if
        return false
    end if

    ' ---- live TV
    if m.fatal
        if k = "ok"
            HideMessage()
            m.errCount = 0
            m.triedOnce = false
            m.fatal = false
            if m.started then TuneIdx(m.curIdx) else LoadAll()
            return true
        end if
        if (k = "up" or k = "down" or k = "channelup" or k = "channeldown") and m.started
            HideMessage()
            m.fatal = false
            if k = "up" or k = "channelup" then Flip(1) else Flip(-1)
            return true
        end if
        return k <> "back"
    end if

    if not m.started then return k <> "back"

    if k = "up" or k = "channelup"
        Flip(1)
        return true
    end if
    if k = "down" or k = "channeldown"
        Flip(-1)
        return true
    end if
    ' OK opens the guide (the in-app menu). Do not bind play/pause or tune to OK.
    if k = "ok"
        OpenGuide()
        return true
    end if
    ' Options (*) during full-screen video is reserved for Roku (cert 4.4), so live TV
    ' leaves it alone. On Demand is reached from the guide: OK, then * or the ON DEMAND chip.
    if k = "options" then return false
    if k = "left" or k = "right" or k = "info"
        ShowBannerCurrent()
        return true
    end if
    if k = "play"
        TogglePause()
        return true
    end if
    if k = "replay"
        InstantReplay()
        return true
    end if
    if k = "back"
        OpenConfirm()
        return true
    end if
    if Len(k) = 1 and k >= "0" and k <= "9"
        OnDigit(ToInt(k))
        return true
    end if
    return false
end function

sub InstantReplay()
    if m.playMode <> "live" and m.playMode <> "vod" then return
    curPos = m.video.position
    if curPos > 15 then m.video.seek = curPos - 15 else m.video.seek = 0
end sub

sub TogglePause()
    if m.playMode <> "live" and m.playMode <> "vod" then return
    if m.video.state = "playing"
        m.video.control = "pause"
        ShowMessage("PAUSED", "Press Play to rejoin the live schedule.", 0)
    else if m.video.state = "paused"
        HideMessage()
        if m.playMode = "live"
            TuneIdx(m.curIdx)
        else
            m.video.control = "resume"
        end if
    end if
end sub

sub OnDigit(d as Integer)
    maxDigits = 3
    if Len(m.digitBuffer) >= maxDigits then m.digitBuffer = ""
    m.digitBuffer = m.digitBuffer + StrI(d).Trim()
    m.digits.text = m.digitBuffer
    m.digits.visible = true
    t = m.top.FindNode("digitTimer")
    t.control = "stop"
    if Len(m.digitBuffer) >= maxDigits then t.duration = 0.25 else t.duration = 1.2
    t.control = "start"
end sub

sub onDigitTimer()
    n = ToInt(m.digitBuffer)
    m.digitBuffer = ""
    m.digits.visible = false
    if n <= 0 then return
    idx = ChannelIndexByNumber(n)
    if idx >= 0
        TuneIdx(idx)
    else
        ShowMessage("NO CHANNEL " + StrI(n).Trim(), "There is no channel with that number.", 2)
    end if
end sub
