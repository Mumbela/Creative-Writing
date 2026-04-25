local function stringify(val)
  return pandoc.utils.stringify(val)
end

local function escape_latex(text)
  text = text:gsub("\\", "\\textbackslash{}")
  text = text:gsub("([%%&%$#_%{%}])", "\\%1")
  text = text:gsub("~", "\\textasciitilde{}")
  text = text:gsub("%^", "\\textasciicircum{}")
  return text
end

local function escape_xml(text)
  text = text:gsub("&", "&amp;")
  text = text:gsub("<", "&lt;")
  text = text:gsub(">", "&gt;")
  return text
end

local function build_meta_map(meta)
  local m = {}
  for k, v in pairs(meta) do
    m[k] = stringify(v)
  end
  return m
end

local function replace_vars(text, meta_map, format)
  return (text:gsub("{{(.-)}}", function(key)
    if meta_map[key] ~= nil then
      local value = meta_map[key]
      if format == "latex" then
        return escape_latex(value)
      elseif format == "openxml" then
        return escape_xml(value)
      end
      return value
    end
    return "{{" .. key .. "}}"
  end))
end

function Pandoc(doc)
  local meta_map = build_meta_map(doc.meta)
  return doc:walk({
    Str = function(el)
      local replaced = replace_vars(el.text, meta_map)
      if replaced ~= el.text then
        return pandoc.Str(replaced)
      end
    end,
    RawInline = function(el)
      local replaced = replace_vars(el.text, meta_map, el.format)
      if replaced ~= el.text then
        return pandoc.RawInline(el.format, replaced)
      end
    end,
    RawBlock = function(el)
      local replaced = replace_vars(el.text, meta_map, el.format)
      if replaced ~= el.text then
        return pandoc.RawBlock(el.format, replaced)
      end
    end
  })
end
