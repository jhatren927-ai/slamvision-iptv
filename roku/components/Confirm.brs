' Back on live TV: one small menu (cert 4.6 allows one confirm dialog on exit).
' ON DEMAND | SEARCH | KEEP WATCHING | LEAVE. ON DEMAND is focused, so Back then OK opens On Demand.

sub ConfirmInit()
    m.confirmPick = 0
    m.confirmIds = ["cfOd", "cfSearch", "cfKeep", "cfExit"]
end sub

sub OpenConfirm()
    m.confirm.visible = true
    m.confirmPick = 0
    StyleConfirm()
end sub

sub CloseConfirm()
    m.confirm.visible = false
end sub

sub StyleConfirm()
    for i = 0 to m.confirmIds.Count() - 1
        bg = m.top.FindNode(m.confirmIds[i] + "Bg")
        lbl = m.top.FindNode(m.confirmIds[i])
        if i = m.confirmPick
            bg.color = "0xFACC15FF"
            lbl.color = "0x001144FF"
        else
            bg.color = "0x1A2744FF"
            lbl.color = "0xFACC15FF"
        end if
    end for
end sub

function HandleConfirmKey(k as String) as Boolean
    n = m.confirmIds.Count()
    if k = "left"
        if m.confirmPick > 0 then m.confirmPick = m.confirmPick - 1
        StyleConfirm()
        return true
    end if
    if k = "right"
        if m.confirmPick < n - 1 then m.confirmPick = m.confirmPick + 1
        StyleConfirm()
        return true
    end if
    if k = "back"
        CloseConfirm()
        return true
    end if
    if k = "ok"
        pick = m.confirmPick
        CloseConfirm()
        if pick = 0
            OpenCatalog()
        else if pick = 1
            OpenCatalog()
            OpenSearchKeyboard()
        else if pick = 3
            DLog("exit requested")
            m.top.appExit = true
        end if
        return true
    end if
    return true
end function
