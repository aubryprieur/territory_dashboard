require "test_helper"

class SeoTest < ActionDispatch::IntegrationTest
  test "le sitemap liste les pages publiques" do
    get sitemap_path
    assert_response :success
    assert_equal "application/xml", response.media_type
    [root_path, contact_path, sources_donnees_path, mentions_legales_path].each do |path|
      assert_includes response.body, "<loc>http://www.example.com#{path}</loc>"
    end
    assert_not_includes response.body, "sign_in"
  end

  test "la page d'accueil est indexable, avec description, canonical et aperçu de partage" do
    get root_path
    assert_response :success
    assert_select "html[lang=fr]"
    assert_select "meta[name=description]"
    assert_select "link[rel=canonical][href=?]", "http://www.example.com/"
    assert_select "meta[name=robots]", count: 0
    assert_select "meta[property='og:image'][content=?]", "http://www.example.com/og-image.jpg"
  end

  test "la canonical d'une page ignore les paramètres" do
    get contact_path(objet: "devis")
    assert_select "link[rel=canonical][href=?]", "http://www.example.com/contact"
    assert_select "title", "Nous contacter · Copas data"
  end

  test "les pages non déclarées ne sont pas indexées" do
    get new_user_session_path
    assert_select "meta[name=robots][content=noindex]"
    assert_select "link[rel=canonical]", count: 0
  end
end
