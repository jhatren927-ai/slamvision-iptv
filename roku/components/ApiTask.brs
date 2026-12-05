sub init()
    m.top.functionName = "doWork"
end sub

sub doWork()
    kind = m.top.kind
    try
        DoWorkInner(kind)
    catch e
        m.top.response = { ok: false, kind: kind, error: FormatErr(e) }
    end try
end sub

sub DoWorkInner(kind as String)
    res = HttpGet(m.top.url)
    if not res.ok and kind = "guide"
        ' Site API unreachable: try the GitHub copy, but only if it is not expired.
        alt = HttpGet(GuideUrl())
        if alt.ok
            g = ParseXmltv(alt.body)
            if IsTrue(g.ok) and GuideCovers(g, UtcNow(), 3600)
                g.source = "xmltv"
                m.top.response = { ok: true, kind: kind, guide: g }
                return
            end if
        end if
    end if
    if not res.ok
        m.top.response = { ok: false, kind: kind, error: res.error }
        return
    end if
    if kind = "playlist"
        channels = ParseM3U(res.body)
        m.top.response = { ok: true, kind: kind, channels: channels, count: channels.Count() }
    else if kind = "guide"
        g = ParseGuideJson(res.body)
        if not IsTrue(g.ok)
            m.top.response = { ok: false, kind: kind, error: ToStr(g.error) }
        else
            m.top.response = { ok: true, kind: kind, guide: g }
        end if
    else if kind = "now"
        nowp = ParseNowJson(res.body)
        if nowp = invalid
            m.top.response = { ok: false, kind: kind, error: "Bad data from server" }
        else
            m.top.response = { ok: true, kind: kind, now: nowp, receivedAt: UtcNow() }
        end if
    else
        m.top.response = { ok: false, kind: kind, error: "Unknown request" }
    end if
end sub
