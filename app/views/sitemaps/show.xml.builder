xml.instruct! :xml, version: "1.0", encoding: "UTF-8"
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9" do
  @pages.each do |page|
    xml.url do
      xml.loc "#{site_base_url}#{page[:path]}"
      xml.lastmod page[:lastmod].iso8601 if page[:lastmod]
    end
  end
end
