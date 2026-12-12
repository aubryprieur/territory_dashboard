# Référencement (moteurs de recherche) et aperçus de partage (LinkedIn, e-mail, messageries).
#
# Par défaut, une page n'est PAS indexée (meta robots « noindex ») : seules les pages publiques
# qui appellent `seo` dans leur vue sont proposées aux moteurs de recherche. Oublier `seo` sur
# une nouvelle page la laisse donc hors de Google, jamais l'inverse.
#
#   <% seo title: "Contact", description: "Demandez une présentation…" %>
#
# Pensez à ajouter aussi la page au sitemap (SitemapsController::PAGES).
module SeoHelper
  SITE_NAME = "Copas data".freeze
  DEFAULT_TITLE = "Copas data · Observatoire social de territoire".freeze
  DEFAULT_DESCRIPTION = "Observatoire social de territoire prêt à l'emploi pour les CCAS, CIAS et intercommunalités : " \
                        "indicateurs par commune et par quartier (IRIS), cartes, comparaisons et exports, " \
                        "conçu par Copas.".freeze
  OG_IMAGE_PATH = "/og-image.jpg".freeze
  OG_IMAGE_ALT = "Copas data, observatoire social de territoire : carte d'un indicateur par quartier".freeze

  # Déclare la page comme indexable, avec son titre et sa description.
  # title: nil garde le titre par défaut du site (page d'accueil).
  def seo(title: nil, description:)
    content_for(:seo_title, title) if title
    content_for(:seo_description, description)
    content_for(:seo_indexable, "1")
  end

  def seo_title
    title = content_for(:seo_title)
    title.present? ? "#{title} · #{SITE_NAME}" : DEFAULT_TITLE
  end

  def seo_description
    content_for(:seo_description).presence || DEFAULT_DESCRIPTION
  end

  def seo_indexable?
    content_for?(:seo_indexable)
  end

  # Adresse publique du site. En production, on force le domaine principal (APP_HOST) pour que
  # l'adresse technique Scalingo ne soit jamais présentée aux moteurs comme l'adresse officielle.
  def site_base_url
    if Rails.env.production?
      "https://#{ENV.fetch('APP_HOST', 'data.copas.coop')}"
    else
      request.base_url
    end
  end

  # Adresse canonique de la page : sans paramètres (?objet=devis…), pour éviter les doublons.
  def canonical_url
    "#{site_base_url}#{request.path}"
  end

  def seo_meta_tags
    tags = [tag.meta(name: "description", content: seo_description)]

    if seo_indexable?
      tags << tag.link(rel: "canonical", href: canonical_url)
      tags << tag.meta(property: "og:url", content: canonical_url)
    else
      tags << tag.meta(name: "robots", content: "noindex")
    end

    tags += [
      tag.meta(property: "og:type", content: "website"),
      tag.meta(property: "og:site_name", content: SITE_NAME),
      tag.meta(property: "og:locale", content: "fr_FR"),
      tag.meta(property: "og:title", content: seo_title),
      tag.meta(property: "og:description", content: seo_description),
      tag.meta(property: "og:image", content: "#{site_base_url}#{OG_IMAGE_PATH}"),
      tag.meta(property: "og:image:width", content: "1200"),
      tag.meta(property: "og:image:height", content: "630"),
      tag.meta(property: "og:image:alt", content: OG_IMAGE_ALT),
      tag.meta(name: "twitter:card", content: "summary_large_image")
    ]

    safe_join(tags, "\n    ")
  end
end
