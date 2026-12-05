' Live TV: mid-show tuning, channel flipping, banner, auto-advance, error recovery.

sub TuneIdx(idx as Integer)
    try
    n = m.channels.Count()
    if n = 0 then return
    if idx < 0 or idx >= n then idx = 0
    if m.curIdx >= 0 and m.curIdx <> idx then m.prevIdx = m.curIdx
    m.curIdx = idx
    ch = m.channels[idx]
    m.curId = ch.id
    PrefSet("lastChannel", ch.id)
    m.tuneToken = m.tuneToken + 1
    token = m.tuneToken
    m.top.FindNode("endTimer").control = "stop"
    HideMessageIfNotFatal()
    ShowStatic(true, "TUNING CH " + StrI(ToInt(ch.number)).Trim() + "…")
    ShowBanner(ch, OnNowProgram(m.guideData, ch.id, ServerNow()))
    m.loading.visible = false
    url = ApiBase() + "/api/channels/" + UriEscape(ch.id) + "/now"
    ApiGet("now", url, "onNowResp")
    m.pendingNowToken = token
    catch e
        DLog("tune error: " + FormatErr(e))
        ShowFatal("NO SIGNAL", "Couldn't tune this channel. Press OK to try again.")
    end try
end sub


sub onNowResp(event as Object)
    try
    res = event.GetData()
    m.tasks.Delete("now")
    token = m.pendingNowToken
    if res = invalid then return
    if token <> m.tuneToken then return
    if m.ui = "vod" or m.ui = "catalog" then return
    ch = CurrentChannel()
    if ch = invalid then return
    if res.ok and IsAA(res.now)
        nowp = res.now
        if ToInt(nowp.serverTime) > 0
            m.skewSec = ToInt(nowp.serverTime) - ToInt(res.receivedAt)
            DLog("clock skew " + StrI(m.skewSec).Trim() + "s")
        end if
        plan = PlayPlanFromNow(nowp, ServerNow())
        ApplyPlan(ch, plan)
    else
        DLog("now failed: " + ToStr(res.error) + " — falling back to guide")
        plan = PlayPlanFromGuide(m.guideData, ch, ServerNow())
        ApplyPlan(ch, plan)
    end if
    catch e
        DLog("now error: " + FormatErr(e))
        ch = CurrentChannel()
        if ch <> invalid then ApplyPlan(ch, PlayPlanFromGuide(m.guideData, ch, ServerNow()))
    end try
end sub

sub ApplyPlan(ch as Object, plan as Object)
    try
    if plan = invalid then return
    if plan.action = "play" and plan.program <> invalid and ToStr(plan.program.url) <> ""
        PlayLive(ch, plan.program, ToInt(plan.offsetSec))
    else
        nxt = plan.nextProg
        untilAt = ToInt(plan.until)
        ShowStandBy(ch, nxt, untilAt)
    end if
    catch e
        DLog("plan error: " + FormatErr(e))
        ShowFatal("NO SIGNAL", "Couldn't start this tape. Press OK to try again.")
    end try
end sub

sub PlayLive(ch as Object, prog as Object, startSec as Integer)
    url = ToStr(prog.url)
    if url = "" then return
    DLog("PLAY live ch " + ToStr(ch.number) + " '" + ToStr(prog.title) + "' start=" + StrI(startSec).Trim() + "s " + url)
    m.playMode = "live"
    m.curProg = prog
    m.fatal = false
    c = CreateObject("roSGNode", "ContentNode")
    c.url = url
    c.streamFormat = StreamFormatFor(url)
    c.title = ToStr(prog.title)
    c.description = ToStr(prog.episode)
    c.HDPosterUrl = ch.logo
    if startSec > 5 then c.PlayStart = startSec
    m.wantStart = startSec
    m.video.enableUI = false
    m.video.content = c
    m.video.control = "play"
    ShowBanner(ch, prog)
    ArmTuneTimer()
    ArmEndTimer(ToInt(prog.stop))
end sub

sub ShowStandBy(ch as Object, nxt as Dynamic, untilAt as Integer)
    DLog("STAND BY ch " + ToStr(ch.number))
    m.playMode = "standby"
    m.curProg = invalid
    m.video.control = "stop"
    ShowStatic(false, "")
    m.loading.visible = false
    subLine = "CH " + StrI(ToInt(ch.number)).Trim() + " will be right back"
    if nxt <> invalid
        subLine = "Up next on CH " + StrI(ToInt(ch.number)).Trim() + ": " + ToStr(nxt.title) + " at " + FormatClockAt(ToInt(nxt.start))
    end if
    ShowMessage("STAND BY", subLine, 0)
    SignalLaunched()
    whenAt = untilAt
    if whenAt <= 0 then whenAt = ServerNow() + 60
    ArmEndTimer(whenAt)
end sub

sub ArmTuneTimer()
    t = m.top.FindNode("tuneTimer")
    t.control = "stop"
    t.duration = 150
    t.control = "start"
end sub

sub ArmEndTimer(untilAt as Integer)
    t = m.top.FindNode("endTimer")
    t.control = "stop"
    waitSec = untilAt - ServerNow() + 2
    if waitSec < 2 then waitSec = 2
    if waitSec > 4 * 3600 then waitSec = 4 * 3600
    t.duration = waitSec
    t.control = "start"
end sub

sub onEndTimer()
    if m.ui = "vod" or m.ui = "catalog" then return
    DLog("end timer — retune ch idx " + StrI(m.curIdx).Trim())
    TuneIdx(m.curIdx)
end sub

sub Flip(dir as Integer)
    n = m.channels.Count()
    if n = 0 then return
    base = m.curIdx
    if m.pendingIdx >= 0 then base = m.pendingIdx
    m.pendingIdx = (base + dir + n) mod n
    ch = m.channels[m.pendingIdx]
    ShowBanner(ch, OnNowProgram(m.guideData, ch.id, ServerNow()))
    t = m.top.FindNode("flipTimer")
    t.control = "stop"
    t.control = "start"
end sub

sub onFlipTimer()
    if m.pendingIdx < 0 then return
    idx = m.pendingIdx
    m.pendingIdx = -1
    if m.ui = "tv" or m.ui = "guide" then TuneIdx(idx)
end sub

sub ShowBanner(ch as Object, prog as Dynamic)
    if ch = invalid then return
    m.top.FindNode("bNum").text = StrI(ToInt(ch.number)).Trim()
    m.top.FindNode("bChan").text = UCase(ToStr(ch.name))
    m.top.FindNode("bClock").text = ClockText()
    title = ""
    meta = ""
    leftSec = 0
    dur = 0
    elapsed = 0
    if prog <> invalid
        title = ToStr(prog.title)
        if ToStr(prog.episode) <> "" then title = title + "  ·  " + ToStr(prog.episode)
        dur = ToInt(prog.duration)
        if dur <= 0 and ToInt(prog.stop) > ToInt(prog.start) then dur = ToInt(prog.stop) - ToInt(prog.start)
        if ToInt(prog.start) > 0
            elapsed = ServerNow() - ToInt(prog.start)
            if elapsed < 0 then elapsed = 0
            leftSec = ToInt(prog.stop) - ServerNow()
            if leftSec < 0 then leftSec = 0
            if dur > 0 then leftSec = dur - elapsed
            if leftSec < 0 then leftSec = 0
        end if
        meta = JoinParts([prog.year, RemainingText(leftSec)], "  " + Chr(183) + "  ")
    end if
    m.top.FindNode("bTitle").text = title
    m.top.FindNode("bMeta").text = meta
    bar = m.top.FindNode("bProgress")
    if dur > 0 and elapsed > 0
        w = Int(1540 * elapsed / dur)
        if w < 1 then w = 1
        if w > 1540 then w = 1540
        bar.width = w
        bar.visible = true
    else
        bar.width = 1
    end if
    m.banner.visible = (m.ui = "tv")
    t = m.top.FindNode("bannerTimer")
    t.control = "stop"
    t.control = "start"
end sub

sub ShowBannerCurrent()
    ch = CurrentChannel()
    if ch = invalid then return
    prog = m.curProg
    if prog = invalid then prog = OnNowProgram(m.guideData, ch.id, ServerNow())
    ShowBanner(ch, prog)
end sub

sub onBannerTimer()
    m.banner.visible = false
end sub

sub HideMessageIfNotFatal()
    if m.fatal then m.fatal = false
    HideMessage()
end sub

sub onVideoState()
    st = m.video.state
    DLog("video state " + st + " mode=" + m.playMode)
    if st = "playing"
        m.top.FindNode("tuneTimer").control = "stop"
        ShowStatic(false, "")
        m.loading.visible = false
        if m.playMode = "live" or m.playMode = "vod"
            m.errCount = 0
            m.triedOnce = false
        end if
        if m.playMode = "live" and m.wantStart > 5
            curPos = m.video.position
            if curPos < m.wantStart - 15
                DLog("seek to " + StrI(m.wantStart).Trim() + "s (was " + StrI(Int(curPos)).Trim() + ")")
                m.video.seek = m.wantStart
            end if
            m.wantStart = 0
        end if
        SignalLaunched()
    else if st = "buffering"
        if m.playMode = "live" then ShowStatic(true, m.stLabel.text)
    else if st = "finished"
        if m.playMode = "live"
            OnLiveFinished()
        else if m.playMode = "vod"
            SaveVodBookmark(true)
            m.vodId = ""
            CloseVod()
        else if m.playMode = "svod"
            CloseArchiveVideo()
        end if
    else if st = "error"
        HandlePlaybackError(m.video.errorMsg)
    end if
end sub

sub OnLiveFinished()
    ' Tape ended before the slot did: stand by until the schedule moves on.
    ch = CurrentChannel()
    prog = m.curProg
    if ch = invalid
        TuneIdx(m.curIdx)
        return
    end if
    if prog <> invalid and ToInt(prog.stop) - ServerNow() > 5
        nxt = NextProgramAfter(m.guideData, ch.id, ToInt(prog.stop))
        ShowStandBy(ch, nxt, ToInt(prog.stop))
        return
    end if
    TuneIdx(m.curIdx)
end sub

sub onTuneTimeout()
    st = m.video.state
    if st = "playing" or st = "paused" then return
    if m.playMode = "live"
        HandlePlaybackError("Timed out waiting for the stream")
    end if
end sub

sub HandlePlaybackError(errMsg as Dynamic)
    m.top.FindNode("tuneTimer").control = "stop"
    DLog("playback error (" + m.playMode + "): " + ToStr(errMsg))
    if m.playMode = "svod"
        ArchivePlaybackError(errMsg)
        return
    end if
    if m.playMode = "vod"
        ShowMessage("NO SIGNAL", "This tape won't play right now.", 4)
        CloseVod()
        return
    end if
    if m.playMode <> "live" and m.playMode <> "standby" and m.playMode <> "none" then return
    m.errCount = m.errCount + 1
    if m.errCount >= 8
        m.video.control = "stop"
        ShowFatal("NO SIGNAL", "Nothing is coming in. Press OK to try again.")
        return
    end if
    if not m.triedOnce
        m.triedOnce = true
        ShowMessage("NO SIGNAL", "This tape won't play right now. Trying again…", 3)
        TuneIdx(m.curIdx)
        return
    end if
    ' Skip ahead to the next show, then the next channel.
    m.triedOnce = false
    ch = CurrentChannel()
    nxt = invalid
    if ch <> invalid
        afterAt = ServerNow()
        if m.curProg <> invalid then afterAt = ToInt(m.curProg.stop)
        nxt = NextProgramAfter(m.guideData, ch.id, afterAt)
    end if
    if nxt <> invalid and ToStr(nxt.url) <> ""
        ShowMessage("NO SIGNAL", "Skipping to the next show…", 3)
        PlayLive(ch, nxt, 0)
        return
    end if
    ' next channel
    n = m.channels.Count()
    if n > 1
        ShowMessage("NO SIGNAL", "Skipping to the next channel…", 3)
        TuneIdx((m.curIdx + 1) mod n)
        return
    end if
    ShowFatal("NO SIGNAL", "Nothing is coming in. Press OK to try again.")
end sub
