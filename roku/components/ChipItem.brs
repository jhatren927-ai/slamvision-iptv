sub init()
    m.bg = m.top.FindNode("bg")
    m.lbl = m.top.FindNode("lbl")
    m.lbl.font = MakeFont("Oswald-Bold.ttf", 24)
end sub

sub onContent()
    c = m.top.itemContent
    if c = invalid then return
    m.lbl.text = UCase(c.title)
    onFocus()
end sub

sub onFocus()
    c = m.top.itemContent
    on = m.top.gridHasFocus and m.top.focusPercent > 0.5
    if on
        m.bg.color = "0xFACC15FF"
        m.lbl.color = "0x0A0E18FF"
    else if c <> invalid and IsTrue(c.current)
        m.bg.color = "0x24345CFF"
        m.lbl.color = "0xFFFFFFFF"
    else
        m.bg.color = "0x121A2EFF"
        m.lbl.color = "0xFFFFFFFF"
    end if
end sub
