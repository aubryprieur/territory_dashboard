# Plan du site pour les moteurs de recherche (/sitemap.xml), déclaré dans public/robots.txt.
# Ne liste que les pages publiques indexables (celles qui appellent `seo` dans leur vue, cf. SeoHelper).
class SitemapsController < ApplicationController
  skip_before_action :check_password_setup_required

  # [nom de la route, date de dernière modification du contenu (nil si inconnue)]
  PAGES = [
    [:root, nil],
    [:contact, nil],
    [:sources_donnees, Date.new(2026, 11, 25)],
    [:mentions_legales, Date.new(2026, 11, 25)],
    [:confidentialite, Date.new(2026, 11, 25)],
    [:cgu, Date.new(2026, 11, 25)],
    [:accessibilite, Date.new(2026, 11, 25)]
  ].freeze

  def show
    @pages = PAGES.map { |route, lastmod| { path: public_send("#{route}_path"), lastmod: lastmod } }
    expires_in 1.day, public: true
    respond_to(&:xml)
  end
end
