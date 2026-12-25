require "test_helper"

# Bloc « Accueil du jeune enfant » (Cnaf, API /childcare-offer/*) : années affichées et cas particuliers de 2024.
class ChildcareOfferTest < ActionView::TestCase
  helper DashboardController._helpers

  MODES = %w[eaje_psu eaje_hors_psu eaje preschool childminder home_care individual].freeze

  setup do
    view.define_singleton_method(:cached_equipment_points) { |*| nil }
    view.define_singleton_method(:cached_epci_communes) { |*| nil }
  end

  # Réponse de l'API : total de 1 000 places en 2017, + 10 par an ; taux global de 50 %, + 1 point par an
  def offer(code, years, detailed: true)
    data = years.to_h do |y|
      row = { "detailed" => detailed, "rate_global" => 50.0 + y - 2017 }
      if detailed
        MODES.each { |m| row.merge!("places_#{m}" => 100.0, "rate_#{m}" => 10.0, "places_#{m}_share" => 10.0) }
        row.merge!("places_total" => 1000.0 + 10 * (y - 2017), "children_under3_estimate" => 2000)
      end
      [y.to_s, row]
    end
    { "territory" => { "code" => code }, "available_years" => years, "childcare_data" => data }
  end

  def render_offer(commune:, others: 2017..2024)
    view.assign(territory_name: "Commune test", epci_code: "999999999", department_code: "99", region_code: "98",
                cc_data: commune, epci_cc_data: offer("999999999", others.to_a), department_cc_data: offer("99", others.to_a),
                region_cc_data: offer("98", others.to_a), france_cc_data: offer("FE", others.to_a))
    render partial: "dashboard/childcare_offer"
    rendered.gsub(/\s+/, " ")
  end

  test "2024 devient la dernière année, comparée à 2019" do
    html = render_offer(commune: offer("59350", (2017..2024).to_a))
    assert_includes html, "selon la Cnaf (2017-2024)"
    assert_includes html, "Places d'accueil par mode (2024)"
    assert_match(/57[.,]0/, html) # taux global 2024
    assert_includes html, "depuis 2019"
    assert_no_match(/depuis 2018/, html)
    assert_no_match(/ne publie le détail/, html)
    assert_no_match(/Pierrefitte/, html)
  end

  test "sans 2024 dans l'API, l'affichage reste sur 2023 comparée à 2018" do
    html = render_offer(commune: offer("59350", (2017..2023).to_a), others: 2017..2023)
    assert_includes html, "selon la Cnaf (2017-2023)"
    assert_includes html, "depuis 2018"
    assert_no_match(/2024/, html)
  end

  test "commune non détaillée : taux global seul, détail de l'EPCI" do
    html = render_offer(commune: offer("01001", [2020, 2021], detailed: false))
    assert_includes html, "seul le taux de couverture global est disponible"
    assert_includes html, "Places d'accueil par mode (2024)"
  end

  test "commune qui n'est plus publiée en 2024 : dernière année détaillée annoncée" do
    html = render_offer(commune: offer("93059", (2017..2023).to_a))
    assert_includes html, "ne le publie plus après 2023"
    assert_no_match(/seul le taux de couverture global est disponible/, html)
  end

  test "Saint-Denis : rupture de périmètre signalée à partir de 2024" do
    assert_includes render_offer(commune: offer("93066", (2017..2024).to_a)), "incluent Pierrefitte-sur-Seine"
  end

  test "Saint-Denis : pas de note tant que 2024 est absente" do
    html = render_offer(commune: offer("93066", (2017..2023).to_a), others: 2017..2023)
    assert_no_match(/Pierrefitte/, html)
  end

  test "territoire sans donnée 2019 : comparaison à sa première année disponible" do
    html = render_offer(commune: offer("59350", (2020..2024).to_a)) # ex. Métropole de Lille, code créé en 2020
    assert_includes html, "+40 places"
    assert_includes html, "depuis 2020"
    assert_includes html, "2020→2024"
    assert_no_match(/depuis 2019/, html)
  end

  test "commune détaillée depuis 2024 seulement : pas de « depuis » sans évolution" do
    html = render_offer(commune: offer("59350", [2024]))
    synthese = html[/<!-- Synthèse -->.*<!-- 1\. Taux/]
    assert_includes synthese, "places pour 100 enfants de moins de 3 ans"
    assert_no_match(/depuis/, synthese)
  end

  test "données indisponibles : message, sans erreur" do
    view.assign(territory_name: "Commune test")
    render partial: "dashboard/childcare_offer"
    assert_includes rendered, "indisponibles pour ce territoire"
  end
end
