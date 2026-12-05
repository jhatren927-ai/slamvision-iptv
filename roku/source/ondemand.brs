' On Demand library: JSON index + one JSON file per shelf.
' Pure functions (no SceneGraph nodes) so tests/run_parse.brs can cover them.

function OdBase() as String
    ' Durable path: /ondemand/ can briefly disappear while the feed refreshes.
    return FeedBase() + "/logos/ondemand"
end function

function OdFallbackBase() as String
    return FeedBase() + "/ondemand"
end function

function OdIndexUrls() as Object
    return [OdBase() + "/index.json", OdFallbackBase() + "/index.json"]
end function

function OdShelfUrls(shelfId as String) as Object
    f = UriEscape(shelfId) + ".json"
    return [OdBase() + "/" + f, OdFallbackBase() + "/" + f]
end function

function OdSectionOrder() as Object
    return ["Just Added", "Shows & Eras", "Promotions", "Star Channels"]
end function

' Index JSON text -> { ok, error, shelves: [{id,title,section,count}], sections: [{title,firstRow,rows}], total }
' Shelves are grouped by section (known sections first, in OdSectionOrder; any
' new section after them), keeping the feed's order inside each section.
function OdParseIndex(text as String) as Object
    data = ParseJson(text)
    if not IsAA(data) or not IsArr(data.categories)
        return { ok: false, error: "Bad On Demand index" }
    end if
    order = OdSectionOrder()
    buckets = {}
    names = []
    for each s in order
        buckets[s] = []
        names.Push(s)
    end for
    for each c in data.categories
        if IsAA(c) and ToStr(c.id) <> ""
            sec = ToStr(c.section)
            if sec = "" then sec = "More"
            if buckets[sec] = invalid
                buckets[sec] = []
                names.Push(sec)
            end if
            title = ToStr(c.title)
            if title = "" then title = ToStr(c.id)
            buckets[sec].Push({ id: ToStr(c.id), title: title, section: sec, count: ToInt(c.count) })
        end if
    end for
    shelves = []
    sections = []
    for each sec in names
        rows = buckets[sec]
        if rows.Count() > 0
            sections.Push({ title: sec, firstRow: shelves.Count(), rows: rows.Count() })
            shelves.Append(rows)
        end if
    end for
    if shelves.Count() = 0 then return { ok: false, error: "The On Demand index is empty" }
    return { ok: true, error: "", shelves: shelves, sections: sections, total: ToInt(data.total_entries) }
end function

' Shelf JSON text -> { ok, error, id, title, items: [...] } (raw item AAs)
function OdParseShelf(text as String) as Object
    data = ParseJson(text)
    if not IsAA(data) or not IsArr(data.items)
        return { ok: false, error: "Bad shelf data" }
    end if
    return { ok: true, error: "", id: ToStr(data.id), title: ToStr(data.title), items: data.items }
end function

' Raw shelf item -> the fields a card and the details panel show.
function OdItemFields(e as Object) as Object
    sep = "  " + Chr(183) + "  "
    dur = ToInt(e.duration)
    rt = ""
    if dur > 0 then rt = StrI(Int((dur + 30) / 60)).Trim() + " MIN"
    part = ""
    if ToInt(e.parts) > 1 then part = "PART " + StrI(ToInt(e.part)).Trim() + " OF " + StrI(ToInt(e.parts)).Trim()
    title = ToStr(e.title)
    if title = "" then title = ToStr(e.show)
    if title = "" then title = "Untitled tape"
    return {
        id: ToStr(e.id),
        title: title,
        url: ToStr(e.url),
        logo: ToStr(e.logo),
        duration: dur,
        cardMeta: JoinParts([ToStr(e.year), rt, part], sep),
        detailMeta: JoinParts([ToStr(e.episode), rt, part], sep)
    }
end function

' "ajpw|some-identifier" -> "ajpw" (the shelf most likely to hold a tape id)
function OdShelfForId(itemId as String) as String
    bar = Instr(1, itemId, "|")
    if bar > 1 then return Left(itemId, bar - 1)
    return ""
end function
