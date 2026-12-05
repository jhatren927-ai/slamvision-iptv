' VOD bookmarks stored in the device registry.

function BmAll() as Object
    if m.bookmarks <> invalid then return m.bookmarks
    m.bookmarks = {}
    sec = CreateObject("roRegistrySection", "SlamVision")
    if sec.Exists("bookmarks")
        data = ParseJson(sec.Read("bookmarks"))
        if IsAA(data) then m.bookmarks = data
    end if
    return m.bookmarks
end function

function BmNow() as Integer
    return UtcNow()
end function

function BmGet(id as String) as Integer
    all = BmAll()
    e = all[id]
    if IsArr(e) and e.Count() >= 1 then return ToInt(e[0])
    return 0
end function

sub BmSet(id as String, posSec as Integer)
    if id = "" then return
    all = BmAll()
    if posSec <= 0
        if all.DoesExist(id) then all.Delete(id)
    else
        all[id] = [posSec, BmNow()]
    end if
    maxEntries = 150
    while all.Count() > maxEntries
        oldestKey = ""
        oldestT = 2147483647
        for each k in all
            e = all[k]
            t = 0
            if IsArr(e) and e.Count() >= 2 then t = ToInt(e[1])
            if t < oldestT
                oldestT = t
                oldestKey = k
            end if
        end for
        if oldestKey = "" then exit while
        all.Delete(oldestKey)
    end while
    sec = CreateObject("roRegistrySection", "SlamVision")
    sec.Write("bookmarks", FormatJson(all))
    sec.Flush()
end sub

function FormatTime(sec as Integer) as String
    h = Int(sec / 3600)
    mi = Int((sec mod 3600) / 60)
    s = sec mod 60
    out = ""
    if h > 0 then out = StrI(h).Trim() + ":"
    ms = StrI(mi).Trim()
    if h > 0 and mi < 10 then ms = "0" + ms
    ss = StrI(s).Trim()
    if s < 10 then ss = "0" + ss
    return out + ms + ":" + ss
end function

function PrefGet(key as String, defaultVal as String) as String
    sec = CreateObject("roRegistrySection", "SlamVision")
    if sec.Exists(key) then return sec.Read(key)
    return defaultVal
end function

sub PrefSet(key as String, value as String)
    sec = CreateObject("roRegistrySection", "SlamVision")
    sec.Write(key, value)
    sec.Flush()
end sub
