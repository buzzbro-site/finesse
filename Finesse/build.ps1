<#
  FINESSE static site builder (Windows PowerShell 5.1+, no other dependencies)

  Usage:   powershell -ExecutionPolicy Bypass -File build.ps1
  Output:  .\dist  (upload the contents of this folder to the web server root)

  Edit content in .\src, styles and scripts in .\assets, then rebuild.
#>
param([string]$SiteUrl)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Src  = Join-Path $Root 'src'
$Dist = Join-Path $Root 'dist'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Read-Text([string]$Path) { [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8) }
function Write-Text([string]$Path, [string]$Text) {
  $dir = Split-Path $Path -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [IO.File]::WriteAllText($Path, $Text, $Utf8NoBom)
}
function ConvertTo-Html([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }
function ConvertTo-PlainText([string]$html) { [System.Net.WebUtility]::HtmlDecode(($html -replace '<[^>]+>', '')) }
function ConvertTo-JsonLd($obj) {
  $json = $obj | ConvertTo-Json -Depth 20 -Compress
  "<script type=""application/ld+json"">$json</script>"
}

# ---------------------------------------------------------------- data
$Config = (Read-Text (Join-Path $Src 'config.json')) | ConvertFrom-Json
if ($SiteUrl) { $Config.siteUrl = $SiteUrl }
$Base = $Config.siteUrl.TrimEnd('/')
$Data = (Read-Text (Join-Path $Src 'data\products.json')) | ConvertFrom-Json
$Faqs = (Read-Text (Join-Path $Src 'data\faqs.json')) | ConvertFrom-Json

$Partials = @{}
Get-ChildItem (Join-Path $Src 'partials') -Filter *.html | ForEach-Object { $Partials[$_.BaseName] = Read-Text $_.FullName }
$ProductTemplate = Read-Text (Join-Path $Src 'templates\product.html')

$Items = @()
foreach ($m in $Data.machinery) { $m | Add-Member -NotePropertyName section -NotePropertyValue 'machinery' -Force; $m | Add-Member -NotePropertyName url -NotePropertyValue "/machinery/$($m.slug)/" -Force; $Items += $m }
foreach ($s in $Data.supplies)  { $s | Add-Member -NotePropertyName section -NotePropertyValue 'supplies' -Force;  $s | Add-Member -NotePropertyName url -NotePropertyValue "/finesse-supplies/$($s.slug)/" -Force; $Items += $s }
$BySlug = @{}; foreach ($i in $Items) { $BySlug[$i.slug] = $i }

$Warnings = New-Object System.Collections.ArrayList
$Sitemap  = New-Object System.Collections.ArrayList

# ---------------------------------------------------------------- shared fragments
function Get-Icon([string]$id) { "<svg aria-hidden=""true""><use href=""/assets/img/icons.svg#$id""></use></svg>" }

function Get-Card($it) {
  $badge = ''
  if ($it.partner) { $badge = "<span class=""card-badge"">$(ConvertTo-Html $it.partner)</span>" }
  elseif ($it.section -eq 'supplies') { $badge = '<span class="card-badge">FINESSE SUPPLIES</span>' }
  @"
      <article class="product-card" data-reveal>
        <a class="card-media" href="$($it.url)" tabindex="-1" aria-hidden="true">$badge<img src="/assets/img/$($it.image)" alt="$(ConvertTo-Html $it.alt)" width="480" height="320" loading="lazy" decoding="async"></a>
        <div class="card-body">
          <h3><a href="$($it.url)">$($it.name)</a></h3>
          <p>$($it.short)</p>
          <a class="link-arrow" href="$($it.url)">View details<span class="visually-hidden"> of $($it.name)</span> $(Get-Icon 'i-arrow')</a>
        </div>
      </article>
"@
}


$phoneHref = ($Config.phone -replace '[^\d+]', '')
$waDigits  = ($Config.whatsapp -replace '\D', '')
$phoneText = if ($Config.phoneDisplay) { $Config.phoneDisplay } else { $Config.phone }

if (-not $Config.phone)   { [void]$Warnings.Add('Phone number is empty (src/config.json: phone)') }
if (-not $Config.email)   { [void]$Warnings.Add('Email address is empty (src/config.json: email)') }
if (-not $Config.address) { [void]$Warnings.Add('Business address is empty (src/config.json: address)') }
if (-not $Config.formEndpoint) { [void]$Warnings.Add('Form endpoint is empty: enquiry forms will not send (src/config.json: formEndpoint)') }
if (-not $Config.whatsapp) { [void]$Warnings.Add('WhatsApp number is empty: WhatsApp button is hidden (src/config.json: whatsapp)') }
if ($Base -match 'example\.com') { [void]$Warnings.Add("siteUrl is still the placeholder $Base (src/config.json: siteUrl): canonicals and sitemap use it") }


# Contact block: links always shown; phone / email / WhatsApp / address only when set in config.json
$contactItems = @()
$contactItems += "<li>$(Get-Icon 'i-mail')<span><strong>Enquiries</strong><a href=""/contact/#enquiry"">Send an enquiry</a></span></li>"
$contactItems += "<li>$(Get-Icon 'i-wrench')<span><strong>Service</strong><a href=""/service-support/#service-request"">Request service support</a></span></li>"
if ($Config.phone) { $contactItems += "<li>$(Get-Icon 'i-phone')<span><strong>Phone</strong><a href=""tel:$phoneHref"">$(ConvertTo-Html $phoneText)</a></span></li>" }
if ($Config.email) { $contactItems += "<li>$(Get-Icon 'i-mail')<span><strong>Email</strong><a href=""mailto:$($Config.email)"">$(ConvertTo-Html $Config.email)</a></span></li>" }
if ($waDigits) { $contactItems += "<li>$(Get-Icon 'i-whatsapp')<span><strong>WhatsApp</strong><a href=""https://wa.me/$waDigits"" target=""_blank"" rel=""noopener"">Chat with our team</a></span></li>" }
if ($Config.address) { $contactItems += "<li>$(Get-Icon 'i-pin')<span><strong>Address</strong>$(ConvertTo-Html $Config.address)</span></li>" }
$ContactDetails = ($contactItems | ForEach-Object { "        $_" }) -join "`n"
$FooterContact = ($contactItems -join '')

$social = @()
foreach ($name in 'facebook', 'instagram', 'linkedin', 'youtube') {
  $u = $Config.social.$name
  if ($u) { $label = @{ facebook = 'Facebook'; instagram = 'Instagram'; linkedin = 'LinkedIn'; youtube = 'YouTube' }[$name]; $social += "<li><a href=""$u"" target=""_blank"" rel=""noopener"" aria-label=""FINESSE on $label"">$(Get-Icon "i-$name")</a></li>" }
}
if ($social.Count -eq 0) { [void]$Warnings.Add('No social media links set: footer social icons are hidden (src/config.json: social)') }
$SocialLinks = if ($social.Count) { "<ul class=""social"">$($social -join '')</ul>" } else { '' }

$WhatsappFloat = ''
if ($waDigits) {
  $msg = [uri]::EscapeDataString('Hello FINESSE, I would like to enquire about your machinery.')
  $WhatsappFloat = "<a class=""wa-float"" href=""https://wa.me/$($waDigits)?text=$msg"" target=""_blank"" rel=""noopener"" aria-label=""Enquire on WhatsApp"">$(Get-Icon 'i-whatsapp')</a>"
}

$NavMachinery = ($Data.machinery | ForEach-Object { "            <li><a href=""$($_.url)"">$($_.name)</a></li>" }) -join "`n"
$NavSupplies  = ($Data.supplies  | ForEach-Object { "            <li><a href=""$($_.url)"">$($_.name)</a></li>" }) -join "`n"
$FooterMachinery = ($Data.machinery | ForEach-Object { "        <li><a href=""$($_.url)"">$($_.name)</a></li>" }) -join "`n"
$FooterSupplies  = ($Data.supplies  | ForEach-Object { "        <li><a href=""$($_.url)"">$($_.name)</a></li>" }) -join "`n"

function Get-EnquiryForm([string]$selected, [string]$pagePath, [string]$button = 'Send Enquiry') {
  $opts = New-Object System.Collections.ArrayList
  [void]$opts.Add('        <option value="">Select a product or service</option>')
  [void]$opts.Add('        <optgroup label="Machinery">')
  foreach ($m in $Data.machinery) { $sel = if ($m.name -eq $selected) { ' selected' } else { '' }; [void]$opts.Add("          <option$sel>$($m.name)</option>") }
  [void]$opts.Add('        </optgroup>')
  [void]$opts.Add('        <optgroup label="FINESSE SUPPLIES">')
  foreach ($s in $Data.supplies) { $sel = if ($s.name -eq $selected) { ' selected' } else { '' }; [void]$opts.Add("          <option$sel>$($s.name)</option>") }
  [void]$opts.Add('        </optgroup>')
  [void]$opts.Add('        <optgroup label="Support">')
  foreach ($o in 'Service Support', 'Annual Maintenance Contract (AMC)', 'General Enquiry') { $sel = if ($o -eq $selected) { ' selected' } else { '' }; [void]$opts.Add("          <option$sel>$o</option>") }
  [void]$opts.Add('        </optgroup>')
  $endpoint = if ($Config.formEndpoint) { $Config.formEndpoint } else { '#' }
  $Partials['enquiry-form'].Replace('{{product_options}}', ($opts -join "`n")).Replace('{{form_endpoint}}', $endpoint).Replace('{{form_page}}', $pagePath).Replace('{{form_button}}', $button).Replace('{{fid}}', 'enq')
}

function Get-FaqList {
  $out = foreach ($f in $Faqs) {
@"
      <details class="faq-item">
        <summary><h3>$(ConvertTo-Html $f.q)</h3><span class="faq-icon" aria-hidden="true"></span></summary>
        <div class="faq-answer"><p>$($f.a)</p></div>
      </details>
"@
  }
  $out -join "`n"
}

function Get-Breadcrumb($crumbs) {
  $all = @(, @('Home', '/')) + $crumbs
  $li = @(); $schemaItems = @(); $n = 0
  foreach ($c in $all) {
    $n++
    $name = [string]$c[0]; $path = [string]$c[1]
    if ($n -eq $all.Count) { $li += "<li><span aria-current=""page"">$(ConvertTo-Html $name)</span></li>" }
    else { $li += "<li><a href=""$path"">$(ConvertTo-Html $name)</a></li>" }
    $schemaItems += [ordered]@{ '@type' = 'ListItem'; position = $n; name = $name; item = "$Base$path" }
  }
  $html = "<nav class=""breadcrumb"" aria-label=""Breadcrumb""><ol>$($li -join '')</ol></nav>"
  $schema = [ordered]@{ '@context' = 'https://schema.org'; '@type' = 'BreadcrumbList'; itemListElement = $schemaItems }
  return @($html, $schema)
}

$OrgId = "$Base/#organization"
function Get-OrgSchema {
  $org = [ordered]@{
    '@context'  = 'https://schema.org'
    '@type'     = 'Organization'
    '@id'       = $OrgId
    name        = 'FINESSE'
    legalName   = $Config.legalName
    url         = "$Base/"
    logo        = "$Base/assets/img/favicon.svg"
    description = 'FINESSE is a trusted supplier of advanced printing, laser and computerized embroidery machinery in India, backed by over 40 years of industry experience.'
    areaServed  = 'IN'
    slogan      = 'Technology. Innovation. Trust.'
  }
  if ($Config.phone) { $org.telephone = $Config.phone }
  if ($Config.email) { $org.email = $Config.email }
  if ($Config.address) { $org.address = $Config.address }
  $same = @(); foreach ($n in 'facebook', 'instagram', 'linkedin', 'youtube') { if ($Config.social.$n) { $same += $Config.social.$n } }
  if ($same.Count) { $org.sameAs = $same }
  $site = [ordered]@{ '@context' = 'https://schema.org'; '@type' = 'WebSite'; '@id' = "$Base/#website"; url = "$Base/"; name = 'FINESSE'; publisher = @{ '@id' = $OrgId }; inLanguage = 'en-IN' }
  return @($org, $site)
}

function Get-FaqSchema {
  $q = foreach ($f in $Faqs) { [ordered]@{ '@type' = 'Question'; name = $f.q; acceptedAnswer = [ordered]@{ '@type' = 'Answer'; text = (ConvertTo-PlainText $f.a) } } }
  [ordered]@{ '@context' = 'https://schema.org'; '@type' = 'FAQPage'; mainEntity = @($q) }
}

# ---------------------------------------------------------------- page renderer
function Publish-Page([hashtable]$meta, [string]$body) {
  $path = $meta.path
  $schemas = New-Object System.Collections.ArrayList

  if ($meta.crumbs) {
    $bc = Get-Breadcrumb $meta.crumbs
    $body = $body.Replace('{{breadcrumb}}', $bc[0])
    [void]$schemas.Add($bc[1])
  } else { $body = $body.Replace('{{breadcrumb}}', '') }
  if ($meta.orgSchema) { foreach ($s in (Get-OrgSchema)) { [void]$schemas.Add($s) } }
  if ($meta.faqSchema) { [void]$schemas.Add((Get-FaqSchema)) }

  $body = $body.Replace('{{machinery_cards}}', (($Data.machinery | ForEach-Object { Get-Card $_ }) -join "`n"))
  $body = $body.Replace('{{supplies_cards}}', (($Data.supplies | ForEach-Object { Get-Card $_ }) -join "`n"))
  foreach ($g in 'Printing', 'Laser', 'Embroidery') {
    $body = $body.Replace("{{cards:$g}}", (($Data.machinery | Where-Object { $_.group -eq $g } | ForEach-Object { Get-Card $_ }) -join "`n"))
  }
  $body = $body.Replace('{{timeline}}', $Partials['timeline'])
  $body = $body.Replace('{{final_cta}}', $Partials['final-cta'])
  $body = $body.Replace('{{faq_list}}', (Get-FaqList))
  $body = $body.Replace('{{contact_details}}', $ContactDetails)
  if ($body.Contains('{{enquiry_form}}')) {
    $sel = if ($meta.formSelect) { $meta.formSelect } elseif ($path -eq '/service-support/') { 'Service Support' } else { '' }
    $btn = if ($path -eq '/service-support/') { 'Request Service Support' } else { 'Send Enquiry' }
    $body = $body.Replace('{{enquiry_form}}', (Get-EnquiryForm $sel $path $btn))
  }

  $canonical = if ($path -eq '/404.html') { "$Base/" } else { "$Base$path" }
  $robots = if ($meta.noindex) { 'noindex, follow' } else { 'index, follow, max-image-preview:large' }
  $schemaHtml = ($schemas | ForEach-Object { ConvertTo-JsonLd $_ }) -join "`n"

  $head = $Partials['head'].Replace('{{title}}', (ConvertTo-Html $meta.title)).Replace('{{description}}', (ConvertTo-Html $meta.description)).Replace('{{canonical}}', $canonical).Replace('{{robots}}', $robots).Replace('{{schema}}', $schemaHtml).Replace('{{body_class}}', [string]$meta.bodyClass)

  $header = $Partials['header'].Replace('{{nav_machinery}}', $NavMachinery).Replace('{{nav_supplies}}', $NavSupplies)
  $header = [regex]::Replace($header, '\{\{active:([^}]+)\}\}', {
      param($m)
      $p = $m.Groups[1].Value
      if ($p -eq $path) { 'class="nav-link is-active" aria-current="page"' }
      elseif ($p -ne '/' -and $path.StartsWith($p)) { 'class="nav-link is-active"' }
      else { 'class="nav-link"' }
    })
  $header = $header.Replace("<a href=""$path"">", "<a href=""$path"" aria-current=""page"">")

  $footer = $Partials['footer'].Replace('{{footer_machinery}}', $FooterMachinery).Replace('{{footer_supplies}}', $FooterSupplies).Replace('{{footer_contact}}', $FooterContact).Replace('{{social_links}}', $SocialLinks).Replace('{{whatsapp_float}}', $WhatsappFloat)

  $html = $head + $header + "<main id=""main"">`n" + $body.Trim() + "`n</main>`n" + $footer

  $left = [regex]::Matches($html, '\{\{[^}]+\}\}')
  if ($left.Count) { throw "Unreplaced tokens in ${path}: $(($left | ForEach-Object Value | Select-Object -Unique) -join ', ')" }
  $h1Count = [regex]::Matches($html, '<h1[\s>]').Count
  if ($h1Count -ne 1) { throw "$path has $h1Count H1 headings (expected exactly 1)" }

  $out = if ($path -eq '/') { Join-Path $Dist 'index.html' } elseif ($path.EndsWith('.html')) { Join-Path $Dist $path.TrimStart('/') } else { Join-Path $Dist (Join-Path $path.Trim('/') 'index.html') }
  Write-Text $out $html
  if (-not $meta.noindex) { [void]$Sitemap.Add($path) }
  Write-Host ("  {0,-55} {1}" -f $path, $meta.title)
}

# ---------------------------------------------------------------- build
Write-Host "Building FINESSE site -> $Dist"
if (Test-Path $Dist) { Remove-Item -Recurse -Force $Dist }
New-Item -ItemType Directory -Force -Path $Dist | Out-Null
Copy-Item -Recurse (Join-Path $Root 'assets') (Join-Path $Dist 'assets')

# Static pages
foreach ($file in Get-ChildItem (Join-Path $Src 'pages') -Filter *.html) {
  $raw = Read-Text $file.FullName
  $m = [regex]::Match($raw, '^\s*<!--meta\s*(\{.*?\})\s*-->', 'Singleline')
  if (-not $m.Success) { throw "Missing <!--meta {...} --> block in $($file.Name)" }
  $obj = $m.Groups[1].Value | ConvertFrom-Json
  $meta = @{}; $obj.PSObject.Properties | ForEach-Object { $meta[$_.Name] = $_.Value }
  Publish-Page $meta $raw.Substring($m.Length)
}

# Product & consumable pages
$machineSupport = @"
      <ul class="support-points">
        <li><strong>Installation support:</strong> free installation support for eligible machinery purchases. Please confirm eligibility for your chosen model when you enquire.</li>
        <li><strong>1-year machine warranty:</strong> warranty coverage of one year, subject to applicable terms and conditions. Print heads and consumables are excluded from warranty coverage.</li>
        <li><strong>Technical assistance and after-sales support:</strong> customer assistance and technical support beyond the initial purchase.</li>
        <li><strong>Annual Maintenance Contracts:</strong> AMC options to help you maintain your machinery and support ongoing operations.</li>
      </ul>
      <p><a href="/service-support/">Learn more about FINESSE service and support</a></p>
"@
$supplySupport = @"
      <ul class="support-points">
        <li><strong>Availability and pricing:</strong> contact our team for current stock, pack sizes and pricing.</li>
        <li><strong>Usage guidance:</strong> advice on using DTF film, ink and powder together in your production workflow.</li>
        <li><strong>Repeat supply:</strong> reorder consumables through the same FINESSE team that supports your DTF printer.</li>
      </ul>
      <p class="fine-print">Consumables are not covered under machine warranty.</p>
"@

foreach ($it in $Items) {
  $isMachine = $it.section -eq 'machinery'
  $nameLower = $it.name.ToLower() -replace '\bdtf\b', 'DTF' -replace '\buv\b', 'UV' -replace '\bgalvo\b', 'Galvo'
  $crumbs = if ($isMachine) { @(@('Machinery', '/machinery/'), @($it.name, $it.url)) } else { @(@('FINESSE SUPPLIES', '/finesse-supplies/'), @($it.name, $it.url)) }

  $intro = ($it.intro | ForEach-Object { "      <p>$_</p>" }) -join "`n"
  $features = @(); $n = 0
  foreach ($f in $it.features) { $n++; $features += "        <article class=""feature""><span class=""feature-num"">$('{0:D2}' -f $n)</span><h3>$($f[0])</h3><p>$($f[1])</p></article>" }
  $apps = ($it.applications | ForEach-Object { "        <li>$(Get-Icon 'i-check')$_</li>" }) -join "`n"

  if ($it.specs -and $it.specs.Count) {
    $rows = ($it.specs | ForEach-Object { "          <tr><th scope=""row"">$($_[0])</th><td>$($_[1])</td></tr>" }) -join "`n"
    $specs = "      <table class=""spec-table""><tbody>`n$rows`n      </tbody></table>`n      <p class=""fine-print"">Specifications as published by the manufacturer. Please confirm details with our team before purchase.</p>"
  } else {
    $specs = @"
      <div class="notice">
        $(Get-Icon 'i-info')
        <div>
          <p>We publish technical specifications only from verified manufacturer datasheets. Specifications vary by model, so request the datasheet for the $nameLower you are considering and our team will share the confirmed details.</p>
          <a class="btn btn--navy btn--sm" href="#enquiry">Request Datasheet</a>
        </div>
      </div>
"@
    [void]$Warnings.Add("$($it.name): no verified specifications yet (src/data/products.json: specs)")
  }

  if ($it.models -and $it.models.Count) {
    $mrows = ($it.models | ForEach-Object { "          <tr><th scope=""row"">$($_[0])</th><td>$($_[1])</td></tr>" }) -join "`n"
    $models = "      <table class=""spec-table""><tbody>`n$mrows`n      </tbody></table>"
  } else {
    $models = @"
      <div class="notice">
        $(Get-Icon 'i-info')
        <div>
          <p>$(if ($isMachine) { "Available models and configurations change as manufacturers update their ranges. Contact our team for the current $nameLower models, configurations and a quotation." } else { "Contact our team for the $nameLower sizes and pack options currently available, along with pricing." })</p>
          <a class="btn btn--navy btn--sm" href="#enquiry">$(if ($isMachine) { 'Ask About Available Models' } else { 'Ask About Sizes &amp; Pricing' })</a>
        </div>
      </div>
"@
  }

  $partnerBadge = ''; $partnerNote = ''
  if ($it.partner) {
    $partnerBadge = "<p class=""partner-badge"">Technology brand <strong>$($it.partner)</strong> &middot; Supplied by FINESSE</p>"
    $partnerNote = "      <p class=""fine-print"">$($it.partner) is the original technology brand and a trademark of its owner. FINESSE supplies and supports these machines in India and is not the manufacturer.</p>"
  }

  $asidePoints = if ($isMachine) {
    @('Free installation support for eligible machinery', '1-year machine warranty (terms apply)', 'AMC options and after-sales support') | ForEach-Object { "        <li>$_</li>" }
  } else {
    @('Sourced from trusted suppliers', 'Works alongside FINESSE DTF printers', 'Guidance from the FINESSE team') | ForEach-Object { "        <li>$_</li>" }
  }

  $related = ($it.related | ForEach-Object { if ($BySlug.ContainsKey($_)) { Get-Card $BySlug[$_] } else { throw "Unknown related slug '$_' on $($it.slug)" } }) -join "`n"

  $body = $ProductTemplate
  $body = $body.Replace('{{eyebrow}}', $(if ($isMachine) { "Machinery &middot; $($it.group)" } else { 'FINESSE SUPPLIES' }))
  $body = $body.Replace('{{h1}}', $it.h1).Replace('{{short}}', $it.short).Replace('{{image}}', $it.image).Replace('{{alt}}', (ConvertTo-Html $it.alt))
  $body = $body.Replace('{{models_label}}', $(if ($isMachine) { 'Models' } else { 'Sizes &amp; packs' }))
  $body = $body.Replace('{{models_heading}}', $(if ($isMachine) { "$($it.name): available models" } else { "$($it.name) sizes and pack options" }))
  $body = $body.Replace('{{name_lower}}', $nameLower).Replace('{{name}}', $it.name)
  $body = $body.Replace('{{intro}}', $intro).Replace('{{partner_note}}', $partnerNote).Replace('{{partner_badge}}', $partnerBadge)
  $body = $body.Replace('{{features}}', ($features -join "`n")).Replace('{{applications}}', $apps)
  $body = $body.Replace('{{specs}}', $specs).Replace('{{models}}', $models)
  $body = $body.Replace('{{support_label}}', $(if ($isMachine) { 'Installation &amp; support' } else { 'Ordering &amp; support' }))
  $body = $body.Replace('{{support_heading}}', $(if ($isMachine) { "Installation and support for your $nameLower" } else { "Ordering $($it.name) from FINESSE SUPPLIES" }))
  $body = $body.Replace('{{support}}', $(if ($isMachine) { $machineSupport } else { $supplySupport }))
  $body = $body.Replace('{{aside_points}}', ($asidePoints -join "`n")).Replace('{{related}}', $related)

  Publish-Page @{ path = $it.url; title = $it.title; description = $it.description; crumbs = $crumbs; formSelect = $it.name; bodyClass = 'page-product' } $body
}

# Sitemap & robots
$today = (Get-Date).ToString('yyyy-MM-dd')
$urls = ($Sitemap | Sort-Object { if ($_ -eq '/') { '' } else { $_ } } | ForEach-Object { "  <url><loc>$Base$_</loc><lastmod>$today</lastmod></url>" }) -join "`n"
Write-Text (Join-Path $Dist 'sitemap.xml') "<?xml version=""1.0"" encoding=""UTF-8""?>`n<urlset xmlns=""http://www.sitemaps.org/schemas/sitemap/0.9"">`n$urls`n</urlset>`n"
Write-Text (Join-Path $Dist 'robots.txt') "User-agent: *`nAllow: /`n`nSitemap: $Base/sitemap.xml`n"

Write-Host ""
Write-Host "Built $($Sitemap.Count) indexable pages + 404, sitemap.xml and robots.txt."
if ($Warnings.Count) {
  Write-Host ""
  Write-Host "Before launch:" -ForegroundColor Yellow
  $Warnings | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
}
