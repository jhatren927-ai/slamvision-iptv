' Shared helpers (included by components via <script uri="pkg:/source/utils.brs"/>)

function FeedBase() as String
    return "https://jhatren927-ai.github.io/slamvision-iptv"
end function

function ApiBase() as String
    return "https://ring-channel-tv.emergent.host"
end function

function PlaylistUrl() as String
    return FeedBase() + "/slamvision.m3u"
end function

' Old GitHub Pages XMLTV copy. GitHub only runs its "every 30 minutes" job every 8-19 hours,
' so this file is usually expired. Kept only as a fallback when the site API is down.
function GuideUrl() as String
    return FeedBase() + "/guide.xml"
end function

' The live guide, straight from the site (same feed the website and Android app use).
' 6 hours so the 2-hour grid never runs out (the site allows up to 12).
function GuideApiUrl() as String
    return ApiBase() + "/api/guide?hours=6"
end function

function LogoUrl(channelId as String) as String
    if channelId = "" then return FeedBase() + "/logo.png"
    return FeedBase() + "/logos/" + channelId + ".png"
end function

function ToStr(v as Dynamic) as String
    if v = invalid then return ""
    t = Type(v)
    if t = "String" or t = "roString" then return v
    if t = "Integer" or t = "roInt" or t = "roInteger" or t = "LongInteger" or t = "roLongInteger"
        return StrI(v).Trim()
    end if
    if t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" or t = "roIntrinsicDouble"
        return StrI(Int(v)).Trim()
    end if
    if t = "Boolean" or t = "roBoolean"
        if v then return "true"
        return "false"
    end if
    return ""
end function

function ToInt(v as Dynamic) as Integer
    if v = invalid then return 0
    t = Type(v)
    if t = "String" or t = "roString" then return Int(Val(v))
    if t = "Integer" or t = "roInt" or t = "roInteger" then return v
    if t = "LongInteger" or t = "roLongInteger" or t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" or t = "roIntrinsicDouble"
        return Int(v)
    end if
    return 0
end function

function IsArr(v as Dynamic) as Boolean
    return v <> invalid and Type(v) = "roArray"
end function

function IsAA(v as Dynamic) as Boolean
    return v <> invalid and Type(v) = "roAssociativeArray"
end function

function IsTrue(v as Dynamic) as Boolean
    if v = invalid then return false
    t = Type(v)
    if t = "Boolean" or t = "roBoolean" then return v
    return false
end function

function MakeFont(file as String, size as Integer) as Object
    f = CreateObject("roSGNode", "Font")
    f.uri = "pkg:/fonts/" + file
    f.size = size
    return f
end function

function JoinParts(parts as Object, sep as String) as String
    out = ""
    for each p in parts
        s = ToStr(p)
        if s <> ""
            if out <> "" then out = out + sep
            out = out + s
        end if
    end for
    return out
end function

sub DLog(msg as String)
    print "[SlamVision] "; msg
end sub

function PadNum(n as Integer) as String
    s = StrI(n).Trim()
    if n < 10 then s = "0" + s
    return s
end function

function StreamFormatFor(url as String) as String
    u = LCase(url)
    if Instr(1, u, ".m3u8") > 0 or Right(u, 4) = ".m3u" then return "hls"
    return "mp4"
end function

function UriEscape(s as String) as String
    ' Percent-encode without roUrlTransfer so this is safe on the render thread.
    out = ""
    hexd = "0123456789ABCDEF"
    n = Len(s)
    for i = 1 to n
        ch = Mid(s, i, 1)
        c = Asc(ch)
        if (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or ch = "-" or ch = "_" or ch = "." or ch = "~"
            out = out + ch
        else
            out = out + "%" + Mid(hexd, Int(c / 16) + 1, 1) + Mid(hexd, (c mod 16) + 1, 1)
        end if
    end for
    return out
end function

function FormatErr(e as Dynamic) as String
    if e = invalid then return "unknown error"
    if IsAA(e)
        return JoinParts([e.number, e.message], " ")
    end if
    return ToStr(e)
end function
