# FINESSE website

Static, SEO-ready website for FINESSE (Traders International): printing, laser and embroidery machinery supplier in India.

## Build and preview

No Node or Python needed, only Windows PowerShell.

```powershell
powershell -ExecutionPolicy Bypass -File build.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File serve.ps1
```

Then open http://localhost:8080/. Upload the **contents of `dist/`** to the web server root to go live.

The build prints a **"Before launch"** list of anything still missing.

## Where to edit

| What | File |
|---|---|
| Domain, phone, email, address, WhatsApp, form endpoint, social links | `src/config.json` |
| Machinery and consumable pages (copy, features, applications, **specs**, **models**) | `src/data/products.json` |
| FAQs (also generates FAQ schema) | `src/data/faqs.json` |
| Home, About, Machinery, Supplies, Service, Contact, legal pages | `src/pages/*.html` (meta block at the top sets URL, title, description, breadcrumb) |
| Header, footer, timeline, final CTA, enquiry form | `src/partials/*.html` |
| Product page layout | `src/templates/product.html` |
| Styles / scripts / images | `assets/` |

## Before launch

1. **`siteUrl`**: set the real domain (used for canonicals, schema and the sitemap).
2. **Contact details**: phone, email and address. The Contact page and footer always show "Send an enquiry" and "Request service support" links; each detail is added below them once it is filled in.
3. **`formEndpoint`**: a form service URL (e.g. Formspree, Getform, or your own handler). The forms post standard `FormData` and include a `_gotcha` honeypot. Until it is set, forms show a "not connected yet" message.
4. **WhatsApp**: add the official number to show the floating WhatsApp button and the contact-page link.
5. **Social links**: footer icons appear only for links that are filled in.
6. **Specifications and models**: add only from verified manufacturer datasheets, as `[label, value]` pairs in `specs` / `models`. Until then each page shows a "Request datasheet" notice. No specs were invented.
7. **Photography**: the gold line illustrations in `assets/img/` are placeholders. Replace each with a real product photo (WebP/JPG, about 1200 x 800), keeping the descriptive file name, and remove the "Illustration" caption in `src/templates/product.html`.
8. **Logo**: the header/footer wordmark is HTML text. Swap in the official FINESSE logo if one exists. Add a PNG logo for `Organization` schema (currently points to the SVG favicon).
9. **Partner logos**: AUDLEY and C.K. LASER are shown as text wordmarks. Use official logos only with the brands' permission.
10. **Testimonials**: the section shows an honest "gathering feedback" panel. Add genuine testimonials only (sample markup is commented in `src/pages/index.html`).
11. **Legal pages**: Privacy Policy and Terms are drafts and need legal review.
12. Submit `sitemap.xml` in Google Search Console.

## SEO already in place

- One H1 per page (the build fails if not), H2/H3 hierarchy
- Unique title (at most about 60 chars) and meta description (160 or fewer) per page
- Canonical URLs, Open Graph tags, `robots.txt`, `sitemap.xml`
- Organization + WebSite schema (home), FAQPage schema (home), BreadcrumbList schema (all inner pages)
- No Product schema, by design: add it only once genuine product data (specs, models) exists
- Clean URLs: `/machinery/dtf-printers/`, `/finesse-supplies/dtf-film/`, and so on
- Keyword-based image file names and alt text, lazy-loaded images
- Internal linking between home, category hub, product pages, consumables and related products
- Breadcrumbs, sticky header, mobile menu, accessible slider, reduced-motion support
