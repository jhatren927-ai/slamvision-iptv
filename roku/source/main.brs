' SlamVision - Roku channel entry point
sub Main(args as Dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.SetMessagePort(port)
    scene = screen.CreateScene("MainScene")
    screen.Show()
    scene.ObserveField("appExit", port)

    ' Deep link at launch (cert 5.1 / 5.2): contentId + mediaType.
    if args <> invalid and args.contentId <> invalid and args.mediaType <> invalid
        scene.launchArgs = { contentId: args.contentId, mediaType: args.mediaType }
    end if

    ' Deep links while the app is already running arrive as roInputEvent.
    input = CreateObject("roInput")
    input.SetMessagePort(port)
    mon = SetupMemoryMonitoring(port)

    while true
        msg = Wait(0, port)
        msgType = Type(msg)
        if msgType = "roSGScreenEvent"
            if msg.IsScreenClosed() then return
        else if msgType = "roSGNodeEvent"
            if msg.GetField() = "appExit" and msg.GetData() = true then return
        else if msgType = "roAppMemoryNotificationEvent"
            OnMemoryNotice(mon, msgType, scene)
        else if msgType = "roDeviceInfoEvent"
            info = msg.GetInfo()
            if info <> invalid and info.generalMemoryLevel <> invalid
                lvl = LCase(info.generalMemoryLevel.ToStr())
                if lvl = "low" or lvl = "critical" then OnMemoryNotice(mon, msgType + " " + lvl, scene)
            end if
        else if msgType = "roInputEvent"
            if msg.IsInput()
                info = msg.GetInfo()
                if info <> invalid and info.contentId <> invalid
                    scene.inputArgs = { contentId: info.contentId, mediaType: info.mediaType }
                end if
            end if
        end if
    end while
end sub

function SetupMemoryMonitoring(port as Object) as Dynamic
    mon = CreateObject("roAppMemoryMonitor")
    if mon <> invalid
        if FindMemberFunction(mon, "SetMessagePort") <> invalid then mon.SetMessagePort(port)
        if FindMemberFunction(mon, "EnableMemoryWarningEvent") <> invalid then mon.EnableMemoryWarningEvent(true)
        if FindMemberFunction(mon, "GetChannelMemoryLimit") <> invalid
            lim = mon.GetChannelMemoryLimit()
            if lim <> invalid then print "[SlamVision] memory limit: "; FormatJson(lim)
        end if
    end if
    di = CreateObject("roDeviceInfo")
    if di <> invalid
        di.SetMessagePort(port)
        if FindMemberFunction(di, "EnableLowGeneralMemoryEvent") <> invalid then di.EnableLowGeneralMemoryEvent(true)
    end if
    return mon
end function

' A memory warning or low-memory event: log the numbers and tell the scene
' to drop far-away On Demand shelves.
sub OnMemoryNotice(mon as Dynamic, msgType as String, scene as Object)
    pct = -1
    avail = -1
    if mon <> invalid
        if FindMemberFunction(mon, "GetMemoryLimitPercent") <> invalid then pct = mon.GetMemoryLimitPercent()
        if FindMemberFunction(mon, "GetChannelAvailableMemory") <> invalid then avail = mon.GetChannelAvailableMemory()
    end if
    print "[SlamVision] memory notice: "; msgType; " used%="; pct; " availableKB="; avail
    scene.lowMemory = true
end sub
