' Feed parsers and mid-show offset math. Keep in sync with tools/parse_feeds.py.

function DisplayName(channelId as String, name as String) as String
    cid = channelId.Trim()
    n = name.Trim()
    ln = LCase(n)
    if LCase(cid) = "rndm" or ln = "random wrestling" or ln = "random" then return "Surprise TV"
    if ln = "wwe" or ln = "wwf" or ln = "wwwf" then return UCase(n)
    if n <> "" then return n
    return cid
end function

function SplitExtinf(rest as String) as Integer
    inQuote = false
    n = Len(rest)
    for i = 1 to n
        ch = Mid(rest, i, 1)
        if ch = Chr(34)
            if inQuote then inQuote = false else inQuote = true
        else if ch = "," and not inQuote
            return i
        end if
    end for
    return 0
end function

function ParseAttrs(s as String) as Object
    out = {}
    n = Len(s)
    i = 1
    while i <= n
        ch = Mid(s, i, 1)
        if (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z") or ch = "_"
            startAt = i
            i = i + 1
            while i <= n
                c = Mid(s, i, 1)
                if (c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c = "_" or c = "-"
                    i = i + 1
                else
                    exit while
                end if
            end while
            key = Mid(s, startAt, i - startAt)
            while i <= n and Mid(s, i, 1) = " "
                i = i + 1
            end while
            if i <= n and Mid(s, i, 1) = "="
                i = i + 1
                while i <= n and Mid(s, i, 1) = " "
                    i = i + 1
                end while
                if i <= n and Mid(s, i, 1) = Chr(34)
                    i = i + 1
                    vStart = i
                    while i <= n and Mid(s, i, 1) <> Chr(34)
                        i = i + 1
                    end while
                    out[key] = Mid(s, vStart, i - vStart)
                    if i <= n then i = i + 1
                end if
            end if
        else
            i = i + 1
        end if
    end while
    return out
end function

function ParseM3U(text as String) as Object
    channels = []
    pending = invalid
    duration = -1
    title = ""
    lines = text.Split(Chr(10))
    for each raw in lines
        line = raw.Trim()
        if line <> ""
            isExtinf = (Left(line, 8) = "#EXTINF:")
            isComment = (Left(line, 1) = "#")
            if isExtinf
                rest = Mid(line, 9)
                comma = SplitExtinf(rest)
                meta = rest
                title = ""
                if comma > 0
                    meta = Left(rest, comma - 1)
                    title = Mid(rest, comma + 1).Trim()
                end if
                durTok = meta
                sp = Instr(1, meta, " ")
                if sp > 0 then durTok = Left(meta, sp - 1)
                duration = Val(durTok)
                pending = ParseAttrs(meta)
            else if not isComment and pending <> invalid
                cid = ToStr(pending.Lookup("tvg-id"))
                name = ToStr(pending.Lookup("tvg-name"))
                if name = "" then name = title
                if name = "" then name = cid
                channels.Push({
                    id: cid,
                    name: DisplayName(cid, name),
                    number: ToInt(pending.Lookup("tvg-chno")),
                    group: ToStr(pending.Lookup("group-title")),
                    logo: LogoUrl(cid),
                    url: line,
                    duration: duration,
                    title: title
                })
                ' bs:disable-next-line: LINT1005
                pending = invalid
            end if
        end if
    end for
    return SortChannels(channels)
end function

function SortChannels(channels as Object) as Object
    n = channels.Count()
    if n < 2 then return channels
    ' insertion sort by number, then id
    for i = 1 to n - 1
        cur = channels[i]
        j = i
        while j > 0
            prev = channels[j - 1]
            cn = ToInt(cur.number)
            pn = ToInt(prev.number)
            if cn = 0 then cn = 10000
            if pn = 0 then pn = 10000
            if pn < cn or (pn = cn and ToStr(prev.id) <= ToStr(cur.id))
                exit while
            end if
            channels[j] = prev
            j = j - 1
        end while
        channels[j] = cur
    end for
    return channels
end function

function UtcNow() as Integer
    dt = CreateObject("roDateTime")
    return dt.AsSeconds()
end function

function IsoToSeconds(s as String) as Integer
    ' Returns 0 if unparseable. No zone = UTC. Mirrors tools/parse_feeds.py parse_iso.
    if s = invalid or s = "" then return 0
    t = s.Trim()
    if t = "" then return 0
    ' normalize space separator and trailing Z
    t = t.Replace(" ", "T")
    zoneSec = 0
    hasZone = false
    if Right(t, 1) = "Z"
        hasZone = true
        t = Left(t, Len(t) - 1)
    else
        ' offset at end: +HH:MM / -HH:MM (6 chars) or +HHMM / -HHMM (5 chars)
        n = Len(t)
        signCh = ""
        if n >= 6 and Mid(t, n - 2, 1) = ":"
            signCh = Mid(t, n - 5, 1)
            if signCh = "+" or signCh = "-"
                hasZone = true
                hh = ToInt(Mid(t, n - 4, 2))
                mm = ToInt(Mid(t, n - 1, 2))
                zoneSec = (hh * 60 + mm) * 60
                if signCh = "-" then zoneSec = -zoneSec
                t = Left(t, n - 6)
            end if
        end if
        if not hasZone and n >= 5
            signCh = Mid(t, n - 4, 1)
            if signCh = "+" or signCh = "-"
                hasZone = true
                hh = ToInt(Mid(t, n - 3, 2))
                mm = ToInt(Mid(t, n - 1, 2))
                zoneSec = (hh * 60 + mm) * 60
                if signCh = "-" then zoneSec = -zoneSec
                t = Left(t, n - 5)
            end if
        end if
    end if
    ' drop fractional seconds
    dot = Instr(1, t, ".")
    if dot > 0 then t = Left(t, dot - 1)
    ' expect YYYY-MM-DDTHH:MM[:SS]
    if Len(t) = 16 then t = t + ":00"
    if Len(t) < 19 then return 0
    ' Compute the epoch with plain integer math (no roDateTime parsing, so the
    ' device's time zone setting can never leak in). Fields are UTC here.
    yr = ToInt(Mid(t, 1, 4))
    mo = ToInt(Mid(t, 6, 2))
    dy = ToInt(Mid(t, 9, 2))
    hr = ToInt(Mid(t, 12, 2))
    mi = ToInt(Mid(t, 15, 2))
    se = ToInt(Mid(t, 18, 2))
    if yr < 1970 or mo < 1 or mo > 12 or dy < 1 or dy > 31 then return 0
    unix = DaysFromCivil(yr, mo, dy) * 86400 + hr * 3600 + mi * 60 + se
    ' If a zone was present, the fields were local to that zone.
    ' Android: ms -= sign * offMin. sign + means east, so we subtract zoneSec (already signed).
    if hasZone then unix = unix - zoneSec
    return unix
end function

' Days since 1970-01-01 for a proleptic Gregorian date (Howard Hinnant's algorithm).
function DaysFromCivil(yr as Integer, mo as Integer, dy as Integer) as Integer
    y = yr
    if mo <= 2 then y = y - 1
    era = Int(y / 400)
    yoe = y - era * 400
    mp = mo + 9
    if mo > 2 then mp = mo - 3
    doy = Int((153 * mp + 2) / 5) + dy - 1
    doe = yoe * 365 + Int(yoe / 4) - Int(yoe / 100) + doy
    return era * 146097 + doe - 719468
end function

function XmltvToSeconds(s as String) as Integer
    if s = invalid or s = "" then return 0
    t = s.Trim()
    if Len(t) < 14 then return 0
    iso = Mid(t, 1, 4) + "-" + Mid(t, 5, 2) + "-" + Mid(t, 7, 2) + "T" + Mid(t, 9, 2) + ":" + Mid(t, 11, 2) + ":" + Mid(t, 13, 2)
    rest = Mid(t, 15).Trim()
    if rest = "Z" or rest = ""
        return IsoToSeconds(iso + "Z")
    end if
    return IsoToSeconds(iso + rest)
end function

function RemainingText(secondsLeft as Integer) as String
    if secondsLeft <= 0 then return "ENDING"
    totalMin = Int((secondsLeft + 59) / 60)
    h = Int(totalMin / 60)
    m = totalMin - h * 60
    if h > 0 and m > 0 then return StrI(h).Trim() + "H " + StrI(m).Trim() + "M LEFT"
    if h > 0 then return StrI(h).Trim() + "H LEFT"
    return StrI(m).Trim() + "M LEFT"
end function

function FloorHalfHour(unix as Integer) as Integer
    return unix - (unix mod 1800)
end function

function LiveOffset(startUnix as Integer, nowUnix as Integer, durationSec as Integer) as Object
    off = nowUnix - startUnix
    if off < 0 then off = 0
    isStandby = false
    if durationSec > 0 and off >= durationSec - 3 then isStandby = true
    return { offsetSec: off, isStandby: isStandby }
end function

function FormatClockAt(unix as Integer) as String
    dt = CreateObject("roDateTime")
    dt.FromSeconds(unix)
    dt.ToLocalTime()
    h = dt.GetHours()
    mi = dt.GetMinutes()
    ampm = "AM"
    if h >= 12 then ampm = "PM"
    h = h mod 12
    if h = 0 then h = 12
    mm = StrI(mi).Trim()
    if mi < 10 then mm = "0" + mm
    return StrI(h).Trim() + ":" + mm + " " + ampm
end function

function ClockText() as String
    return FormatClockAt(UtcNow())
end function

function XmlText(el as Dynamic) as String
    if el = invalid then return ""
    if el.Count() = 0 then return ""
    return el[0].GetText()
end function

function ParseXmltv(text as String) as Object
    xml = CreateObject("roXMLElement")
    if not xml.Parse(text)
        return { ok: false, error: "Could not parse the guide" }
    end if
    channels = []
    for each el in xml.GetNamedElements("channel")
        attrs = el.GetAttributes()
        cid = ToStr(attrs.id)
        names = el.GetNamedElements("display-name")
        name = cid
        number = 0
        if names.Count() > 0 then name = names[0].GetText()
        if names.Count() > 1 then number = ToInt(names[1].GetText())
        channels.Push({
            id: cid,
            name: DisplayName(cid, name),
            number: number,
            logo: LogoUrl(cid)
        })
    end for
    programs = []
    byChannel = {}
    windowStart = 0
    windowEnd = 0
    for each el in xml.GetNamedElements("programme")
        attrs = el.GetAttributes()
        startAt = XmltvToSeconds(ToStr(attrs.start))
        stopAt = XmltvToSeconds(ToStr(attrs.stop))
        if startAt > 0 and stopAt > 0
            title = XmlText(el.GetNamedElements("title"))
            if title = "" then title = "Untitled"
            episode = XmlText(el.GetNamedElements("sub-title"))
            dur = 0
            lens = el.GetNamedElements("length")
            if lens.Count() > 0
                dur = ToInt(lens[0].GetText())
                units = LCase(ToStr(lens[0].GetAttributes().units))
                if Left(units, 3) = "min" then dur = dur * 60
            end if
            if dur <= 0 then dur = stopAt - startAt
            if dur < 0 then dur = 0
            prog = {
                channel: ToStr(attrs.channel),
                start: startAt,
                stop: stopAt,
                title: title,
                episode: episode,
                duration: dur
            }
            programs.Push(prog)
            cid = prog.channel
            if byChannel[cid] = invalid then byChannel[cid] = []
            byChannel[cid].Push(prog)
            if windowStart = 0 or startAt < windowStart then windowStart = startAt
            if stopAt > windowEnd then windowEnd = stopAt
        end if
    end for
    return {
        ok: true,
        channels: SortChannels(channels),
        programs: programs,
        byChannel: byChannel,
        windowStart: windowStart,
        windowEnd: windowEnd
    }
end function

' Parses the site's /api/guide JSON into the same shape ParseXmltv returns.
function ParseGuideJson(text as String) as Object
    o = ParseJson(text)
    if not IsAA(o) then return { ok: false, error: "Could not parse the guide" }
    if not IsArr(o.rows) then return { ok: false, error: "Guide has no rows" }
    channels = []
    programs = []
    byChannel = {}
    for each row in o.rows
        if IsAA(row) and IsAA(row.channel)
            cid = ToStr(row.channel.id)
            if cid <> ""
                name = ToStr(row.channel.name)
                if name = "" then name = cid
                channels.Push({ id: cid, name: DisplayName(cid, name), number: ToInt(row.channel.number), logo: LogoUrl(cid) })
                list = []
                if IsArr(row.slots)
                    for each s in row.slots
                        if IsAA(s)
                            p = s.program
                            if not IsAA(p) then p = {}
                            startAt = IsoToSeconds(ToStr(s.start))
                            stopAt = IsoToSeconds(ToStr(s.end))
                            if startAt > 0 and stopAt > startAt
                                title = ToStr(p.title).Trim()
                                if title = "" then title = ToStr(p.raw_title).Trim()
                                if title = "" then title = "Untitled"
                                pid = ToStr(p.id)
                                if pid = "" then pid = ToStr(p.identifier)
                                prog = { channel: cid, id: pid, start: startAt, stop: stopAt, title: title, episode: ToStr(p.episode), year: ToStr(p.year), duration: stopAt - startAt }
                                list.Push(prog)
                                programs.Push(prog)
                            end if
                        end if
                    end for
                end if
                byChannel[cid] = list
            end if
        end if
    end for
    return {
        ok: true,
        source: "api",
        channels: SortChannels(channels),
        programs: programs,
        byChannel: byChannel,
        windowStart: IsoToSeconds(ToStr(o.window_start)),
        windowEnd: IsoToSeconds(ToStr(o.window_end)),
        serverTime: IsoToSeconds(ToStr(o.server_time))
    }
end function

' True when the guide still has listings at least [aheadSec] past [nowUnix].
function GuideCovers(guide as Dynamic, nowUnix as Integer, aheadSec as Integer) as Boolean
    if guide = invalid then return false
    return ToInt(guide.windowEnd) >= nowUnix + aheadSec
end function

function ProgramsFor(guide as Object, channelId as String) as Object
    out = []
    if guide = invalid then return out
    if IsAA(guide.byChannel)
        hit = guide.byChannel[channelId]
        if IsArr(hit) then return hit
        return out
    end if
    if not IsArr(guide.programs) then return out
    for each p in guide.programs
        if p.channel = channelId then out.Push(p)
    end for
    return out
end function

function OnNowProgram(guide as Object, channelId as String, nowUnix as Integer) as Dynamic
    for each p in ProgramsFor(guide, channelId)
        if p.start <= nowUnix and nowUnix < p.stop then return p
    end for
    return invalid
end function

function NextProgramAfter(guide as Object, channelId as String, afterUnix as Integer) as Dynamic
    nxt = invalid
    for each p in ProgramsFor(guide, channelId)
        if p.start >= afterUnix
            if nxt = invalid or p.start < nxt.start then nxt = p
        end if
    end for
    return nxt
end function

function MergeLineup(m3u as Object, guide as Object) as Object
    byId = {}
    if IsArr(m3u)
        for each c in m3u
            byId[c.id] = c
        end for
    end if
    out = []
    seen = {}
    if guide <> invalid and IsArr(guide.channels)
        for each ch in guide.channels
            cid = ch.id
            seen[cid] = true
            m = byId[cid]
            url = ""
            group = ""
            if m <> invalid
                url = ToStr(m.url)
                group = ToStr(m.group)
            end if
            name = ch.name
            if name = "" and m <> invalid then name = m.name
            if name = "" then name = cid
            number = ToInt(ch.number)
            if number = 0 and m <> invalid then number = ToInt(m.number)
            out.Push({ id: cid, name: name, number: number, group: group, logo: LogoUrl(cid), url: url })
        end for
    end if
    ' The guide is the live lineup. Channels only in the (often stale) playlist are dropped,
    ' otherwise retired channels show up as rows with no listings.
    haveGuide = (guide <> invalid and IsArr(guide.channels) and guide.channels.Count() > 0)
    if IsArr(m3u) and not haveGuide
        for each c in m3u
            if seen[c.id] = invalid
                out.Push({ id: c.id, name: c.name, number: ToInt(c.number), group: ToStr(c.group), logo: LogoUrl(c.id), url: ToStr(c.url) })
            end if
        end for
    end if
    return SortChannels(out)
end function

function ParseSlot(obj as Dynamic) as Dynamic
    if not IsAA(obj) then return invalid
    prog = obj.program
    if not IsAA(prog) then prog = {}
    startAt = IsoToSeconds(ToStr(obj.start))
    endAt = IsoToSeconds(ToStr(obj.end))
    if startAt = 0 or endAt = 0 then return invalid
    url = ToStr(prog.stream_url).Trim()
    if url = ""
        ident = ToStr(prog.identifier).Trim()
        fname = ToStr(prog.file_name).Trim()
        if ident <> "" and fname <> ""
            url = "https://archive.org/download/" + UriEscape(ident) + "/" + UriEscape(fname)
        end if
    end if
    title = ToStr(prog.title)
    if title = "" then title = ToStr(prog.raw_title)
    if title = "" then title = "Untitled"
    pid = ToStr(prog.id)
    if pid = "" then pid = ToStr(prog.identifier)
    return {
        id: pid,
        title: title,
        episode: ToStr(prog.episode),
        year: ToStr(prog.year),
        duration: ToInt(prog.duration),
        url: url,
        start: startAt,
        stop: endAt,
        identifier: ToStr(prog.identifier)
    }
end function

function ParseNowJson(text as String) as Dynamic
    o = ParseJson(text)
    if not IsAA(o) then return invalid
    current = invalid
    if IsAA(o.current) then current = ParseSlot(o.current)
    up = []
    if IsArr(o.up_next)
        for each item in o.up_next
            slot = ParseSlot(item)
            if slot <> invalid then up.Push(slot)
        end for
    end if
    chId = ""
    if IsAA(o.channel) then chId = ToStr(o.channel.id)
    return {
        serverTime: IsoToSeconds(ToStr(o.server_time)),
        offsetSeconds: ToInt(o.offset_seconds),
        channelId: chId,
        current: current,
        upNext: up
    }
end function

function PlayPlanFromNow(nowp as Object, nowUnix as Integer) as Object
    clock = nowUnix
    if clock = 0 then clock = ToInt(nowp.serverTime)
    cur = nowp.current
    if cur = invalid or ToStr(cur.url) = ""
        nxt = invalid
        if IsArr(nowp.upNext) and nowp.upNext.Count() > 0 then nxt = nowp.upNext[0]
        untilAt = clock + 60
        if nxt <> invalid then untilAt = nxt.start
        return { action: "standby", nextProg: nxt, until: untilAt }
    end if
    info = LiveOffset(cur.start, clock, ToInt(cur.duration))
    if info.isStandby
        nxt = invalid
        if IsArr(nowp.upNext) and nowp.upNext.Count() > 0 then nxt = nowp.upNext[0]
        return { action: "standby", nextProg: nxt, until: cur.stop, program: cur }
    end if
    return { action: "play", program: cur, offsetSec: info.offsetSec }
end function

function PlayPlanFromGuide(guide as Object, channel as Object, nowUnix as Integer) as Object
    prog = OnNowProgram(guide, channel.id, nowUnix)
    if prog = invalid
        nxt = NextProgramAfter(guide, channel.id, nowUnix)
        untilAt = nowUnix + 60
        if nxt <> invalid then untilAt = nxt.start
        return { action: "standby", nextProg: nxt, until: untilAt }
    end if
    url = ToStr(channel.url)
    if url = ""
        return { action: "standby", nextProg: prog, until: prog.stop, program: prog, reason: "no url" }
    end if
    info = LiveOffset(prog.start, nowUnix, ToInt(prog.duration))
    if info.isStandby
        nxt = NextProgramAfter(guide, channel.id, prog.stop)
        return { action: "standby", nextProg: nxt, until: prog.stop, program: prog }
    end if
    play = {
        id: ToStr(prog.id),
        title: prog.title,
        episode: ToStr(prog.episode),
        year: ToStr(prog.year),
        duration: ToInt(prog.duration),
        url: url,
        start: prog.start,
        stop: prog.stop
    }
    return { action: "play", program: play, offsetSec: info.offsetSec }
end function
