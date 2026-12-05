sub init()
    m.isLoader = false
    m.frame = m.top.FindNode("frame")
    m.accent = m.top.FindNode("accent")
    m.title = m.top.FindNode("title")
    m.meta = m.top.FindNode("meta")
    m.title.font = MakeFont("Oswald-Bold.ttf", 28)
    m.meta.font = MakeFont("Oswald-Regular.ttf", 22)
end sub

sub onContent()
    c = m.top.itemContent
    if c = invalid then return
    m.title.text = c.title
    m.meta.text = c.ShortDescriptionLine1
    m.isLoader = (Left(c.id, 2) = "__")
    onFocus()
end sub

sub onFocus()
    if m.isLoader
        m.accent.visible = false
        if m.top.focusPercent > 0.5 and m.top.rowListHasFocus then m.frame.color = "0x1A2744FF" else m.frame.color = "0x0E1424FF"
        m.title.color = "0x8FD3FFFF"
        m.meta.color = "0x8FD3FFFF"
        return
    end if
    m.accent.visible = true
    if m.top.focusPercent > 0.5 and m.top.rowListHasFocus
        m.frame.color = "0xFACC15FF"
        m.title.color = "0x001144FF"
        m.meta.color = "0x001144FF"
        m.accent.color = "0x001144FF"
    else
        m.frame.color = "0x121A2EFF"
        m.title.color = "0xFFFFFFFF"
        m.meta.color = "0x9FB3D9FF"
        m.accent.color = "0xFACC15FF"
    end if
end sub
