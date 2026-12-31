-- Live online English quotes (famous Indian and international figures).
-- No quote list is stored locally; every quote is fetched from online APIs.
-- Session history and a small prefetch buffer stay in memory only for instant switching.

-- Verified Wikiquote page titles (titles only; quotes are always fetched live).
local pages = {
    -- Famous Indian figures
    { title = 'A. P. J. Abdul Kalam', author = 'A. P. J. Abdul Kalam', weight = 3 },
    { title = 'Swami Vivekananda', author = 'Swami Vivekananda', weight = 3 },
    { title = 'Mahatma Gandhi', author = 'Mahatma Gandhi', weight = 2 },
    { title = 'Rabindranath Tagore', author = 'Rabindranath Tagore', weight = 3 },
    { title = 'B. R. Ambedkar', author = 'B. R. Ambedkar', weight = 2 },
    { title = 'Jawaharlal Nehru', author = 'Jawaharlal Nehru', weight = 2 },
    { title = 'Sarojini Naidu', author = 'Sarojini Naidu', weight = 2 },
    { title = 'Subhas Chandra Bose', author = 'Subhas Chandra Bose', weight = 2 },
    -- Famous international figures
    { title = 'Albert Einstein', author = 'Albert Einstein', weight = 2 },
    { title = 'Nelson Mandela', author = 'Nelson Mandela', weight = 2 },
    { title = 'Mark Twain', author = 'Mark Twain', weight = 2 },
    { title = 'Oscar Wilde', author = 'Oscar Wilde', weight = 2 },
    { title = 'Maya Angelou', author = 'Maya Angelou', weight = 2 },
    { title = 'Eleanor Roosevelt', author = 'Eleanor Roosevelt', weight = 2 },
    { title = 'Steve Jobs', author = 'Steve Jobs', weight = 2 },
}

local DUMMYJSON_URL = 'https://dummyjson.com/quotes/random'
local MAX_RECENT = 20
local MAX_HISTORY = 50
local PREFETCH_LOW = 3
local PER_PAGE_SAMPLE = 2

local attempt = 0
local pending, started = false, 0
local needImmediateShow = false
local currentAuthor, currentSource = '', 'wikiquote'
local lastAuthor = ''
local recentQuotes = {}
local history = {}
local historyIndex = 0
local prefetch = {}

local function utf8char(n)
    if n < 128 then return string.char(n) end
    if n < 2048 then return string.char(192 + math.floor(n / 64), 128 + n % 64) end
    if n < 65536 then return string.char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64) end
    return string.char(240 + math.floor(n / 262144), 128 + math.floor(n / 4096) % 64, 128 + math.floor(n / 64) % 64, 128 + n % 64)
end

-- Minimal JSON decoder supporting UTF-8 \uXXXX escapes and surrogate pairs.
local function decodeJSON(s)
    local p, len = 1, #s
    local function ws()
        while p <= len and s:sub(p, p):match('%s') do p = p + 1 end
    end
    local function str()
        p = p + 1
        local out = {}
        while p <= len do
            local c = s:sub(p, p)
            p = p + 1
            if c == '"' then return table.concat(out) end
            if c == '\\' then
                c = s:sub(p, p)
                p = p + 1
                if c == 'u' then
                    local n = tonumber(s:sub(p, p + 3), 16)
                    assert(n, 'Invalid unicode escape')
                    p = p + 4
                    if n >= 0xD800 and n <= 0xDBFF and s:sub(p, p + 1) == '\\u' then
                        local m = tonumber(s:sub(p + 2, p + 5), 16)
                        if m and m >= 0xDC00 and m <= 0xDFFF then
                            n = 0x10000 + (n - 0xD800) * 1024 + (m - 0xDC00)
                            p = p + 6
                        end
                    end
                    c = utf8char(n)
                else
                    c = ({ n = '\n', r = '\r', t = '\t', b = '\b', f = '\f' })[c] or c
                end
            end
            out[#out + 1] = c
        end
        error('Unterminated JSON string')
    end
    local value
    value = function()
        ws()
        local c = s:sub(p, p)
        if c == '"' then return str() end
        if c == '{' or c == '[' then
            local obj, close = {}, (c == '{' and '}' or ']')
            p = p + 1
            ws()
            while p <= len and s:sub(p, p) ~= close do
                if c == '{' then
                    assert(s:sub(p, p) == '"', 'Expected key')
                    local k = str()
                    ws()
                    assert(s:sub(p, p) == ':', 'Expected colon')
                    p = p + 1
                    obj[k] = value()
                else
                    obj[#obj + 1] = value()
                end
                ws()
                local sep = s:sub(p, p)
                if sep == ',' then
                    p = p + 1
                    ws()
                else
                    assert(sep == close, 'Expected closing delimiter')
                    break
                end
            end
            p = p + 1
            return obj
        end
        local token = s:sub(p):match('^([^,%]%}%s]+)')
        assert(token, 'Expected token')
        p = p + #token
        if token == 'true' then return true end
        if token == 'false' then return false end
        if token == 'null' then return nil end
        return tonumber(token)
    end
    return value()
end

local function escapeURL(s)
    return (s:gsub('([^%w%-_%.~])', function(c)
        return string.format('%%%02X', string.byte(c))
    end))
end

local function wasRecentlySeen(q)
    for _, old in ipairs(recentQuotes) do
        if old == q then return true end
    end
    for _, item in ipairs(prefetch) do
        if item.quote == q then return true end
    end
    return false
end

local function rememberQuote(q)
    recentQuotes[#recentQuotes + 1] = q
    if #recentQuotes > MAX_RECENT then
        table.remove(recentQuotes, 1)
    end
end

local function pickWeighted(list)
    local total = 0
    for _, item in ipairs(list) do
        if item.author ~= lastAuthor or #list == 1 then
            total = total + (item.weight or 1)
        end
    end
    local r = math.random(total)
    for _, item in ipairs(list) do
        if item.author ~= lastAuthor or #list == 1 then
            r = r - (item.weight or 1)
            if r <= 0 then return item end
        end
    end
    return list[1]
end

local function cleanWiki(line)
    -- Remove references, nested templates, HTML tags, links, and wiki markup.
    line = line:gsub('<ref[^>]*>.-</ref>', ' '):gsub('<ref[^>]*/>', ' ')
    line = line:gsub('<[bB][rR]%s*/?>', ' ')
    for _ = 1, 4 do
        local nextLine, n = line:gsub('{{[^{}]*}}', '')
        line = nextLine
        if n == 0 then break end
    end
    line = line:gsub('%[%[File:.-%]%]', ''):gsub('%[%[Image:.-%]%]', '')
    line = line:gsub('%[https?://[^%s%]]+%s+([^%]]+)%]', '%1'):gsub('%[https?://[^%]]+%]', '')
    line = line:gsub('%[%[([^%]|]+)|([^%]]+)%]%]', '%2'):gsub('%[%[([^%]]+)%]%]', '%1')
    line = line:gsub("''+", '')
    line = line:gsub('<[^>]+>', ' ')
    line = line:gsub('&quot;', '"'):gsub('&#39;', "'"):gsub('&amp;', '&'):gsub('&nbsp;', ' '):gsub('&mdash;', '—'):gsub('&ndash;', '–')
    -- Strip inline source notes (e.g. "quote -- Book Name").
    line = line:gsub('%s+%-%-%s+.*$', '')
    line = line:gsub('%s+', ' ')
    line = line:gsub('^%s+', ''):gsub('%s+$', '')
    local outerPairs = { { '"', '"' }, { '“', '”' }, { '‘', '’' } }
    for _, pair in ipairs(outerPairs) do
        local o, cl = pair[1], pair[2]
        if #line > #o + #cl and line:sub(1, #o) == o and line:sub(-#cl) == cl then
            line = line:sub(#o + 1, -#cl - 1):gsub('^%s+', ''):gsub('%s+$', '')
        end
    end
    return line
end

local function isValidQuote(q)
    if not q or q == '' then return false end
    if q:find('http', 1, true) or q:find('[{}%[%]<>|]') then return false end
    if q:find('Wikipedia', 1, true) then return false end
    if q:sub(-1) == ':' then return false end
    -- Reject Devanagari characters so quotes stay strictly in English.
    if q:find('\224[\164-\165][\128-\191]') then return false end
    return #q >= 25 and #q <= 155
end

local function extractWikiQuotes(content)
    local choices = {}
    local lines = {}
    for line in (content .. '\n'):gmatch('([^\r\n]*)\r?\n') do
        lines[#lines + 1] = line
    end

    local inSkipSection = false
    for i = 1, #lines do
        local line = lines[i]
        local heading = line:match('^==+%s*(.-)%s*==+%s*$')
        if heading then
            local lower = heading:lower()
            inSkipSection = lower:find('external link', 1, true)
                or lower:find('see also', 1, true)
                or lower:find('reference', 1, true)
                or lower:find('further reading', 1, true)
                or lower:find('misattributed', 1, true)
                or lower:find('quotes about', 1, true)
                or lower:find('about ', 1, true)
        elseif not inSkipSection then
            local raw = nil
            if line:match('^%*[^%*]') then
                raw = line:match('^%*%s*(.+)')
            elseif line:match('^%d+[%.%)]%s+') then
                raw = line:match('^%d+[%.%)]%s+(.+)')
            end

            if raw and not raw:find('http', 1, true) then
                local q = cleanWiki(raw)
                if isValidQuote(q) then
                    choices[#choices + 1] = q
                end
            end
        end
    end
    return choices
end

local function renderQuote(entry)
    -- Escape '#' so Rainmeter doesn't treat it as a variable marker.
    SKIN:Bang('!SetOption', 'MeterQuote', 'Text', (entry.quote:gsub('#', '＃')))
    SKIN:Bang('!SetOption', 'MeterAuthor', 'Text', (entry.author:gsub('#', '＃')))
    SKIN:Bang('!UpdateMeter', '*')
    SKIN:Bang('!Redraw')
end

local function pushHistoryAndShow(entry)
    rememberQuote(entry.quote)
    history[#history + 1] = entry
    if #history > MAX_HISTORY then
        table.remove(history, 1)
    end
    historyIndex = #history
    renderQuote(entry)
end

local function enqueueEntry(entry)
    -- Interleave authors by placing new entries near a random spot when queue isn't empty.
    if #prefetch <= 1 then
        prefetch[#prefetch + 1] = entry
    else
        local pos = math.random(2, #prefetch + 1)
        table.insert(prefetch, pos, entry)
    end
end

local function startRequest()
    if pending and (os.time() - started) <= 8 then
        return
    end
    pending = true
    started = os.time()

    local url
    if attempt == 1 or (attempt == 0 and math.random(100) <= 40) then
        currentSource = 'dummyjson'
        currentAuthor = ''
        url = DUMMYJSON_URL
    else
        currentSource = 'wikiquote'
        local item = pickWeighted(pages)
        currentAuthor = item.author
        lastAuthor = item.author
        url = 'https://en.wikiquote.org/w/api.php?action=query&titles='
            .. escapeURL(item.title)
            .. '&prop=revisions&rvprop=content&rvslots=main&format=json&formatversion=2&ascii=1'
    end

    SKIN:Bang('!SetOption', 'MeasureOnlineQuote', 'URL', url)
    SKIN:Bang('!UpdateMeasure', 'MeasureOnlineQuote')
    SKIN:Bang('!CommandMeasure', 'MeasureOnlineQuote', 'Update')
end

local function ensurePrefetch()
    if #prefetch < PREFETCH_LOW and not pending then
        attempt = 0
        startRequest()
    end
end

function Initialize()
    math.randomseed(os.time())
    math.random(); math.random()
    SKIN:Bang('!SetOption', 'MeterQuote', 'Text', '')
    SKIN:Bang('!SetOption', 'MeterAuthor', 'Text', '')
end

function Update()
    if #history == 0 then
        needImmediateShow = true
        attempt = 0
        startRequest()
    end
    return 0
end

function NextQuote()
    -- 1. Forward through in-memory session history (instant).
    if historyIndex < #history then
        historyIndex = historyIndex + 1
        renderQuote(history[historyIndex])
        ensurePrefetch()
        return
    end

    -- 2. Consume a pre-fetched live quote (instant).
    if #prefetch > 0 then
        local entry = table.remove(prefetch, 1)
        pushHistoryAndShow(entry)
        ensurePrefetch()
        return
    end

    -- 3. Queue empty (e.g. right at startup): fetch live and display immediately.
    needImmediateShow = true
    attempt = 0
    startRequest()
end

function PrevQuote()
    if historyIndex > 1 then
        historyIndex = historyIndex - 1
        renderQuote(history[historyIndex])
    end
end

function Loaded()
    if not pending then return end
    pending = false

    local raw = (SKIN:GetMeasure('MeasureOnlineQuote'):GetStringValue() or ''):gsub('^\239\187\191', '')
    local ok, data = pcall(decodeJSON, raw)
    local added = 0

    if currentSource == 'dummyjson' then
        if ok and type(data) == 'table' and type(data.quote) == 'string' then
            local q = data.quote:gsub('^%s+', ''):gsub('%s+$', '')
            local a = (type(data.author) == 'string' and data.author ~= '') and data.author or 'Unknown'
            if isValidQuote(q) and not wasRecentlySeen(q) then
                local entry = { quote = q, author = a }
                if needImmediateShow then
                    needImmediateShow = false
                    pushHistoryAndShow(entry)
                else
                    enqueueEntry(entry)
                end
                added = 1
            end
        end
    else
        if ok and data and data.query and data.query.pages and data.query.pages[1] then
            local page = data.query.pages[1]
            local rev = page.revisions and page.revisions[1]
            local content = rev and rev.slots and rev.slots.main and rev.slots.main.content
            if content and #content > 0 then
                local choices = extractWikiQuotes(content)
                local fresh = {}
                for _, q in ipairs(choices) do
                    if not wasRecentlySeen(q) then
                        fresh[#fresh + 1] = q
                    end
                end
                local pool = (#fresh > 0) and fresh or choices
                local want = math.min(PER_PAGE_SAMPLE, #pool)
                for k = 1, want do
                    local idx = math.random(#pool)
                    local q = table.remove(pool, idx)
                    local entry = { quote = q, author = currentAuthor }
                    if needImmediateShow and k == 1 then
                        needImmediateShow = false
                        pushHistoryAndShow(entry)
                    else
                        enqueueEntry(entry)
                    end
                    added = added + 1
                end
            end
        end
    end

    if added == 0 then
        attempt = attempt + 1
        if attempt <= 3 then
            startRequest()
        else
            Failed()
        end
        return
    end

    attempt = 0
    -- Keep prefetch queue topped up in the background for instant next-quote switching.
    if #prefetch < PREFETCH_LOW then
        startRequest()
    end
end

function Failed()
    pending = false
    if attempt < 2 then
        attempt = attempt + 1
        startRequest()
        return
    end
    needImmediateShow = false
    if #history == 0 then
        SKIN:Bang('!SetOption', 'MeterQuote', 'Text', 'Unable to load quote. Click Next Quote to retry.')
        SKIN:Bang('!SetOption', 'MeterAuthor', 'Text', '')
        SKIN:Bang('!UpdateMeter', '*')
        SKIN:Bang('!Redraw')
    end
end
