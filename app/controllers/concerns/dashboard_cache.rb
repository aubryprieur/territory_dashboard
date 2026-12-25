# app/controllers/concerns/dashboard_cache.rb
module DashboardCache
  extend ActiveSupport::Concern

  private

  # Méthode générique pour la mise en cache des appels API
  # Les réponses vides ou en erreur ne sont jamais mises en cache :
  # un échec ponctuel de l'API ne doit pas masquer des données pendant des heures.
  def cached_api_call(cache_key, expires_in: 1.hour, &block)
    cached = Rails.cache.read(cache_key)
    return cached if cacheable_api_result?(cached)

    Rails.logger.debug "🔄 Cache MISS pour: #{cache_key}"
    result = block.call
    if cacheable_api_result?(result)
      Rails.cache.write(cache_key, result, expires_in: expires_in)
      Rails.logger.debug "✅ Données mises en cache: #{cache_key}"
    else
      Rails.logger.warn "⚠️ Réponse vide ou en erreur, non mise en cache: #{cache_key}"
    end
    result
  rescue => e
    Rails.logger.error "❌ Erreur lors de la mise en cache #{cache_key}: #{e.message}"
    # En cas d'erreur, exécuter directement sans cache
    block.call
  end

  def cacheable_api_result?(value)
    return false if value.blank?
    return false if value.is_a?(Hash) && value.key?("error")
    true
  end

  # Générer une clé de cache basée sur le territoire et la date
  def cache_key_for_territory(territory_code, data_type, date: Date.current)
    "dashboard_#{data_type}_#{territory_code}_#{date.strftime('%Y%m%d')}"
  end

  # Générer une clé de cache pour les données nationales
  def cache_key_for_france(data_type, date: Date.current)
    "dashboard_france_#{data_type}_#{date.strftime('%Y%m%d')}"
  end

  # === MÉTHODES CACHÉES POUR LES DONNÉES PRINCIPALES ===

  def cached_population_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'population')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::PopulationService.get_commune_data(territory_code)
    end
  end

  def cached_children_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'children')
    cached_api_call(cache_key, expires_in: 4.hours) do
      Api::PopulationService.get_children_data(territory_code)
    end
  end


  def cached_schooling_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'schooling')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::SchoolingService.get_commune_schooling(territory_code)
    end
  end

  def cached_childcare_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'childcare')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::ChildcareService.get_coverage_by_commune(territory_code)
    end
  end

  # Naissances domiciliées (état civil INSEE, 2014-2023) d'un territoire : { année => naissances }.
  # La table births contient aussi les EPCI, départements, régions et la France (code F = France entière) ;
  # le type d'objet géographique lève l'ambiguïté entre codes identiques (département 11 / région 11, commune / bassin de vie).
  BIRTHS_GEO_OBJECTS = { commune: "COM", epci: "EPCI", department: "DEP", region: "REG", france: "FRANCE" }.freeze

  def cached_births_series(level, code)
    return {} if code.blank?
    data = level == :commune ? cached_births_data(code) : cached_api_call(cache_key_for_territory(code, "births_#{level}"), expires_in: 12.hours) { Api::PopulationService.get_births_data(code) }
    return {} unless data.is_a?(Array)
    data.select { |r| r["geo_object"] == BIRTHS_GEO_OBJECTS[level] }
        .to_h { |r| [r["time_period"].to_i, r["obs_value"].to_f] }
        .sort.to_h
  end

  def load_births_comparison
    @births_series = {
      commune: cached_births_series(:commune, @territory_code),
      epci: cached_births_series(:epci, @epci_code),
      department: cached_births_series(:department, @department_code),
      region: cached_births_series(:region, @region_code),
      france: cached_births_series(:france, "F")
    }
  end

  def cached_births_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'births')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::PopulationService.get_births_data(territory_code)
    end
  end

  def cached_employment_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'employment')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::EmploymentService.get_commune_employment(territory_code)
    end
  end

  def cached_safety_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'safety')
    cached_api_call(cache_key, expires_in: 4.hours) do
      Api::PublicSafetyService.get_commune_safety(territory_code)
    end
  end

  def cached_family_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'family')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::FamilyService.get_commune_families(territory_code)
    end
  end

  def cached_family_employment_under3_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'family_employment_under3')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::FamilyEmploymentService.get_under3_commune(territory_code)
    end
  end

  def cached_family_employment_3to5_data(territory_code)
    return nil if territory_code.blank? # tableau de bord EPCI : pas de commune
    cache_key = cache_key_for_territory(territory_code, 'family_employment_3to5')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::FamilyEmploymentService.get_3to5_commune(territory_code)
    end
  end

  def cached_commune_geometries(codes_insee)
    return {} if codes_insee.blank?

    cache_key = "commune_geometries_#{codes_insee.sort.join('_')}"
    cached_api_call(cache_key, expires_in: 1.day) do
      CommuneGeometry.where(code_insee: codes_insee)
                     .pluck(:code_insee, :geojson)
                     .to_h
    end
  end

  # Méthode utilitaire pour obtenir les codes INSEE d'un EPCI
  def get_epci_commune_codes(epci_code)
    cache_key = "epci_commune_codes_#{epci_code}"
    cached_api_call(cache_key, expires_in: 1.day) do
      Territory.where(epci: epci_code).pluck(:codgeo)
    end
  end

  # === MÉNAGES (commune, EPCI, département, région, France métropolitaine) ===
  def cached_households_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "households_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      case level
      when :commune then Api::HouseholdService.get_commune_households(code)
      when :epci then Api::HouseholdService.get_epci_households(code)
      when :department then Api::HouseholdService.get_department_households(code)
      when :region then Api::HouseholdService.get_region_households(code)
      when :france then Api::HouseholdService.get_france_households
      end
    end
  end

  # === SCOLARISATION ET DIPLÔMES (commune, EPCI, département, région, France métropolitaine) ===
  def cached_education_training_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "education_training_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::EducationTrainingService.get_france : Api::EducationTrainingService.public_send("get_#{level}", code)
    end
  end

  # Charge les 5 territoires dans @education_data, @epci_education_data, ...
  def load_education_training_comparison
    @education_data = cached_education_training_data(:commune, @territory_code)
    @epci_education_data = cached_education_training_data(:epci, @epci_code)
    @department_education_data = cached_education_training_data(:department, @department_code)
    @region_education_data = cached_education_training_data(:region, @region_code)
    @france_education_data = cached_education_training_data(:france)
  end

  # === EMPLOI ET ACTIVITÉ (commune, EPCI, département, région, France métropolitaine) ===
  def cached_employment_activity_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "employment_activity_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::EmploymentActivityService.get_france : Api::EmploymentActivityService.public_send("get_#{level}", code)
    end
  end

  # Charge les 5 territoires dans @emp_data, @epci_emp_data, ...
  def load_employment_activity_comparison
    @emp_data = cached_employment_activity_data(:commune, @territory_code)
    @epci_emp_data = cached_employment_activity_data(:epci, @epci_code)
    @department_emp_data = cached_employment_activity_data(:department, @department_code)
    @region_emp_data = cached_employment_activity_data(:region, @region_code)
    @france_emp_data = cached_employment_activity_data(:france)
  end

  def cached_housing_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "housing_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::HousingService.get_france : Api::HousingService.public_send("get_#{level}", code)
    end
  end

  # Charge les 5 territoires dans @housing_data, @epci_housing_data, ...
  def load_housing_comparison
    @housing_data = cached_housing_data(:commune, @territory_code)
    @epci_housing_data = cached_housing_data(:epci, @epci_code)
    @department_housing_data = cached_housing_data(:department, @department_code)
    @region_housing_data = cached_housing_data(:region, @region_code)
    @france_housing_data = cached_housing_data(:france)
  end

  def cached_population_structure_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "population_structure_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::PopulationStructureService.get_france : Api::PopulationStructureService.public_send("get_#{level}", code)
    end
  end

  # Charge les 5 territoires dans @pop_data, @epci_pop_data, ...
  def load_population_structure_comparison
    @pop_data = cached_population_structure_data(:commune, @territory_code)
    @epci_pop_data = cached_population_structure_data(:epci, @epci_code)
    @department_pop_data = cached_population_structure_data(:department, @department_code)
    @region_pop_data = cached_population_structure_data(:region, @region_code)
    @france_pop_data = cached_population_structure_data(:france)
  end

  def cached_childcare_offer_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FE", "childcare_offer_v2_#{level}") # v2 : millésime 2024
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::ChildcareOfferService.get_france : Api::ChildcareOfferService.public_send("get_#{level}", code)
    end
  end

  # Charge les 5 territoires dans @cc_data, @epci_cc_data, ...
  def load_childcare_offer_comparison
    @cc_data = cached_childcare_offer_data(:commune, @territory_code)
    @epci_cc_data = cached_childcare_offer_data(:epci, @epci_code)
    @department_cc_data = cached_childcare_offer_data(:department, @department_code)
    @region_cc_data = cached_childcare_offer_data(:region, @region_code)
    @france_cc_data = cached_childcare_offer_data(:france)
  end

  def cached_caf_benefits_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "caf_benefits_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::CafBenefitsService.get_france : Api::CafBenefitsService.public_send("get_#{level}", code)
    end
  end

  # Charge les 5 territoires dans @caf_data, @epci_caf_data, ...
  def load_caf_benefits_comparison
    @caf_data = cached_caf_benefits_data(:commune, @territory_code)
    @epci_caf_data = cached_caf_benefits_data(:epci, @epci_code)
    @department_caf_data = cached_caf_benefits_data(:department, @department_code)
    @region_caf_data = cached_caf_benefits_data(:region, @region_code)
    @france_caf_data = cached_caf_benefits_data(:france)
  end

  def cached_revenues_poverty_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "revenues_poverty_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::RevenuesPovertyService.get_france : Api::RevenuesPovertyService.public_send("get_#{level}", code)
    end
  end

  # Établissements scolaires (Éducation nationale) d'une commune ou d'un EPCI
  def cached_schools_data(level, code)
    return nil if code.blank?
    cache_key = cache_key_for_territory(code, "schools_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) { Api::SchoolsService.public_send("get_#{level}", code) }
  end


  # Immigrés et étrangers (recensement 2023) : commune, EPCI, département, région, France métropolitaine
  def cached_immigration_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "immigration_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::ImmigrationService.get_france : Api::ImmigrationService.public_send("get_#{level}", code)
    end
  end

  def load_immigration_comparison
    @immigration_data = cached_immigration_data(:commune, @territory_code)
    @epci_immigration_data = cached_immigration_data(:epci, @epci_code)
    @department_immigration_data = cached_immigration_data(:department, @department_code)
    @region_immigration_data = cached_immigration_data(:region, @region_code)
    @france_immigration_data = cached_immigration_data(:france)
  end

  # Tissu économique local (Flores 2017 et 2021) : onglets Emploi et Garde d'enfants
  def cached_economic_fabric_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "economic_fabric_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::EconomicFabricService.get_france : Api::EconomicFabricService.public_send("get_#{level}", code)
    end
  end

  def load_economic_fabric_comparison
    @fabric_data = cached_economic_fabric_data(:commune, @territory_code)
    @epci_fabric_data = cached_economic_fabric_data(:epci, @epci_code)
    @department_fabric_data = cached_economic_fabric_data(:department, @department_code)
    @region_fabric_data = cached_economic_fabric_data(:region, @region_code)
    @france_fabric_data = cached_economic_fabric_data(:france)
  end

  # Équipements et services (BPE 2025) : commune (avec densités comparées et distances calculées par l'API)
  def cached_equipment_data(level, code)
    # Tableau de bord EPCI : les équipements « de la commune » sont ceux de l'EPCI
    level, code = :epci, @epci_code if @epci_mode && level == :commune
    return nil if code.blank?
    cache_key = cache_key_for_territory(code, "equipment_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) { Api::EquipmentService.public_send("get_#{level}", code) }
  end

  # Délinquance enregistrée (SSMSI 2016-2025) : commune, EPCI, département, région, France métropolitaine
  def cached_delinquency_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "delinquency_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::DelinquencyService.get_france : Api::DelinquencyService.public_send("get_#{level}", code)
    end
  end

  def load_delinquency_comparison
    # Échelles publiées par le SSMSI uniquement : commune, département, région
    @delinquency_data = cached_delinquency_data(:commune, @territory_code)
    @department_delinquency_data = cached_delinquency_data(:department, @department_code)
    @region_delinquency_data = cached_delinquency_data(:region, @region_code)
  end

  # Indicateurs de développement durable (INSEE / SDES) répartis dans plusieurs onglets
  def cached_sdg_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "sdg_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::SdgIndicatorsService.get_france : Api::SdgIndicatorsService.public_send("get_#{level}", code)
    end
  end

  def cached_job_seekers_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "job_seekers_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::JobSeekersService.get_france : Api::JobSeekersService.public_send("get_#{level}", code)
    end
  end

  # Demandeurs d'emploi (Dares) des 5 territoires
  def load_job_seekers_comparison
    @job_seekers_data = cached_job_seekers_data(:commune, @territory_code)
    @epci_job_seekers_data = cached_job_seekers_data(:epci, @epci_code)
    @department_job_seekers_data = cached_job_seekers_data(:department, @department_code)
    @region_job_seekers_data = cached_job_seekers_data(:region, @region_code)
    @france_job_seekers_data = cached_job_seekers_data(:france)
  end

  def cached_social_housing_data(level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "social_housing_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? Api::SocialHousingService.get_france : Api::SocialHousingService.public_send("get_#{level}", code)
    end
  end

  # Parc locatif social (RPLS) des 5 territoires
  def load_social_housing_comparison
    @social_housing_data = cached_social_housing_data(:commune, @territory_code)
    @epci_social_housing_data = cached_social_housing_data(:epci, @epci_code)
    @department_social_housing_data = cached_social_housing_data(:department, @department_code)
    @region_social_housing_data = cached_social_housing_data(:region, @region_code)
    @france_social_housing_data = cached_social_housing_data(:france)
  end

  # Santé : professionnels, complémentaire santé solidaire, affections de longue durée
  def cached_health_data(service, level, code = nil)
    return nil if level != :france && code.blank?
    cache_key = cache_key_for_territory(code || "FM", "#{service.name.demodulize.underscore}_#{level}")
    cached_api_call(cache_key, expires_in: 12.hours) do
      level == :france ? service.get_france : service.public_send("get_#{level}", code)
    end
  end

  def load_health_professionals_comparison
    s = Api::HealthProfessionalsService
    @health_pro_data = cached_health_data(s, :commune, @territory_code)
    @epci_health_pro_data = cached_health_data(s, :epci, @epci_code)
    @department_health_pro_data = cached_health_data(s, :department, @department_code)
    @region_health_pro_data = cached_health_data(s, :region, @region_code)
    @france_health_pro_data = cached_health_data(s, :france)
  end

  def load_health_insurance_comparison
    s = Api::HealthInsuranceService
    @c2s_data = cached_health_data(s, :commune, @territory_code)
    @epci_c2s_data = cached_health_data(s, :epci, @epci_code)
    @department_c2s_data = cached_health_data(s, :department, @department_code)
    @region_c2s_data = cached_health_data(s, :region, @region_code)
    @france_c2s_data = cached_health_data(s, :france)
  end

  def load_sports_comparison
    s = Api::SportsService
    @sports_data = cached_health_data(s, :commune, @territory_code)
    @epci_sports_data = cached_health_data(s, :epci, @epci_code)
    @department_sports_data = cached_health_data(s, :department, @department_code)
    @region_sports_data = cached_health_data(s, :region, @region_code)
    @france_sports_data = cached_health_data(s, :france)
  end

  def load_associations_comparison
    s = Api::AssociationsService
    @associations_data = cached_health_data(s, :commune, @territory_code)
    @epci_associations_data = cached_health_data(s, :epci, @epci_code)
    @department_associations_data = cached_health_data(s, :department, @department_code)
    @region_associations_data = cached_health_data(s, :region, @region_code)
    @france_associations_data = cached_health_data(s, :france)
  end

  def load_construction_comparison
    s = Api::ConstructionService
    @construction_data = cached_health_data(s, :commune, @territory_code)
    @epci_construction_data = cached_health_data(s, :epci, @epci_code)
    @department_construction_data = cached_health_data(s, :department, @department_code)
    @region_construction_data = cached_health_data(s, :region, @region_code)
    @france_construction_data = cached_health_data(s, :france)
  end

  def load_business_creations_comparison
    s = Api::BusinessCreationsService
    @business_creations_data = cached_health_data(s, :commune, @territory_code)
    @epci_business_creations_data = cached_health_data(s, :epci, @epci_code)
    @department_business_creations_data = cached_health_data(s, :department, @department_code)
    @region_business_creations_data = cached_health_data(s, :region, @region_code)
    @france_business_creations_data = cached_health_data(s, :france)
  end

  def load_tax_households_comparison
    s = Api::TaxHouseholdsService
    @tax_households_data = cached_health_data(s, :commune, @territory_code)
    @epci_tax_households_data = cached_health_data(s, :epci, @epci_code)
    @department_tax_households_data = cached_health_data(s, :department, @department_code)
    @region_tax_households_data = cached_health_data(s, :region, @region_code)
    @france_tax_households_data = cached_health_data(s, :france)
  end

  # Carte IRIS d'un indicateur pour la commune (nil si la commune n'est pas découpée en IRIS)
  def cached_iris_map(indicator)
    return nil if @territory_code.blank?
    data = cached_api_call(cache_key_for_territory(@territory_code, "iris_map_#{indicator}"), expires_in: 12.hours) do
      Api::IrisMapService.get_commune(@territory_code, indicator)
    end
    data.is_a?(Hash) && data["irisee"] ? data : nil
  end

  # Carte carroyée (Filosofi 2021, carreaux de 1 km) : toutes les communes, irisées ou non
  def cached_grid_map(indicator)
    return nil if @territory_code.blank?
    data = cached_api_call(cache_key_for_territory(@territory_code, "grid_map_#{indicator}"), expires_in: 12.hours) do
      Api::GridMapService.get_commune(@territory_code, indicator)
    end
    data.is_a?(Hash) && data["cells"].present? ? data : nil
  end

  def load_fragilities_comparison
    s = Api::FragilitiesService
    @fragilities_data = cached_health_data(s, :commune, @territory_code)
    @epci_fragilities_data = cached_health_data(s, :epci, @epci_code)
    @department_fragilities_data = cached_health_data(s, :department, @department_code)
    @region_fragilities_data = cached_health_data(s, :region, @region_code)
    @france_fragilities_data = cached_health_data(s, :france)
  end

  def load_senior_fragilities_comparison
    s = Api::SeniorFragilitiesService
    @senior_fragilities_data = cached_health_data(s, :commune, @territory_code)
    @epci_senior_fragilities_data = cached_health_data(s, :epci, @epci_code)
    @department_senior_fragilities_data = cached_health_data(s, :department, @department_code)
    @region_senior_fragilities_data = cached_health_data(s, :region, @region_code)
    @france_senior_fragilities_data = cached_health_data(s, :france)
  end

  def load_elderly_care_comparison
    s = Api::ElderlyCareService
    @elderly_care_data = cached_health_data(s, :commune, @territory_code)
    @epci_elderly_care_data = cached_health_data(s, :epci, @epci_code)
    @department_elderly_care_data = cached_health_data(s, :department, @department_code)
    @region_elderly_care_data = cached_health_data(s, :region, @region_code)
    @france_elderly_care_data = cached_health_data(s, :france)
  end

  def load_pass_sport_comparison
    s = Api::PassSportService
    @pass_sport_data = cached_health_data(s, :commune, @territory_code)
    @epci_pass_sport_data = cached_health_data(s, :epci, @epci_code)
    @department_pass_sport_data = cached_health_data(s, :department, @department_code)
    @region_pass_sport_data = cached_health_data(s, :region, @region_code)
    @france_pass_sport_data = cached_health_data(s, :france)
  end

  # Projections démographiques 2023-2033 (API /population-projection/*) : Petite enfance, Enfance-jeunesse, Seniors
  def load_population_projection
    if @epci_mode
      # Tableau de bord EPCI : somme des projections des communes
      return @population_projection = cached_api_call("epci:#{@epci_code}:population_projection:v1", expires_in: 12.hours) do
        Api::PopulationProjectionService.get_epci(@epci_code)
      end
    end
    return @population_projection = nil if @territory_code.blank?
    @population_projection = cached_api_call(cache_key_for_territory(@territory_code, "population_projection"), expires_in: 12.hours) do
      Api::PopulationProjectionService.get_commune(@territory_code)
    end
  end

  # Élections municipales, 1er tour (API /municipal-elections/*), onglet Vie locale
  def load_municipal_elections_comparison
    s = Api::MunicipalElectionsService
    @municipal_elections_data = cached_health_data(s, :commune, @territory_code)
    @epci_municipal_elections_data = cached_health_data(s, :epci, @epci_code)
    @department_municipal_elections_data = cached_health_data(s, :department, @department_code)
    @region_municipal_elections_data = cached_health_data(s, :region, @region_code)
    @france_municipal_elections_data = cached_health_data(s, :france)
  end

  # Précarité énergétique logement (Géodip, ONPE — API /energy-poverty/*), onglet Logement
  def load_energy_poverty_comparison
    s = Api::EnergyPovertyService
    @energy_poverty_data = cached_health_data(s, :commune, @territory_code)
    @epci_energy_poverty_data = cached_health_data(s, :epci, @epci_code)
    @department_energy_poverty_data = cached_health_data(s, :department, @department_code)
    @region_energy_poverty_data = cached_health_data(s, :region, @region_code)
    @france_energy_poverty_data = cached_health_data(s, :france)
  end

  # Synthèse des fragilités (API /fragility-synthesis/*) : onglet Synthèse et encadré « Position parmi les communes »
  # en tête des onglets thématiques (_fragility_ranks)
  def load_fragility_synthesis
    if @epci_mode
      # Tableau de bord EPCI : rangs parmi les EPCI (même nature et France), valeurs des communes membres
      @fragility_synthesis = cached_api_call("epci:#{@epci_code}:fragility_synthesis_v1", expires_in: 12.hours) do
        Api::FragilitySynthesisService.get_epci(@epci_code)
      end
      return
    end
    @fragility_synthesis = cached_api_call(cache_key_for_territory(@territory_code, "fragility_synthesis_v3"), expires_in: 12.hours) do
      Api::FragilitySynthesisService.get_commune(@territory_code)
    end
  end

  # === TABLEAU DE BORD EPCI : données des communes membres (cartes de comparaison des communes) ===
  # Jeu de données de l'API pour chaque clé de données des partials (data_key de comparison_territories)
  EPCI_COMMUNE_DATASETS = {
    "household_data" => "households", "family_data" => "families", "housing_data" => "housing",
    "population_data" => "population-structure", "education_data" => "education-training",
    "employment_data" => "employment-activity", "childcare_data" => "childcare-offer",
    "caf_data" => "caf-benefits", "revenues_data" => "revenues-poverty", "immigration_data" => "immigration",
    "economic_fabric_data" => "economic-fabric", "delinquency_data" => "delinquency", "sdg_data" => "sdg-indicators",
    "job_seekers_data" => "job-seekers", "social_housing_data" => "social-housing",
    "health_professionals_data" => "health-professionals", "health_insurance_data" => "health-insurance",
    "sports_data" => "sports", "associations_data" => "associations", "construction_data" => "construction",
    "business_creations_data" => "business-creations", "tax_households_data" => "tax-households",
    "fragilities_data" => "fragilities", "senior_fragilities_data" => "senior-fragilities",
    "elderly_care_data" => "elderly-care", "pass_sport_data" => "pass-sport", "energy_poverty_data" => "energy-poverty",
    "municipal_elections_data" => "municipal-elections", "equipment_data" => "equipment"
  }.freeze

  # Version de la clé de cache par jeu de données : à augmenter après l'import d'un nouveau millésime dans l'API
  EPCI_COMMUNE_DATASET_VERSIONS = Hash.new("v1").merge("childcare-offer" => "v2").freeze

  def cached_epci_communes(data_key)
    dataset = EPCI_COMMUNE_DATASETS[data_key.to_s]
    return nil unless @epci_mode && @epci_code.present? && dataset
    @epci_communes_cache ||= {}
    @epci_communes_cache[dataset] ||= cached_api_call("epci:#{@epci_code}:communes:#{dataset}:#{EPCI_COMMUNE_DATASET_VERSIONS[dataset]}", expires_in: 24.hours) do
      Api::EpciCommunesDatasetService.get(@epci_code, dataset)
    end
  end

  # Équipements géolocalisés (BPE) pour la carte de localisation : emprise de la commune (+ ~2 km) ou de l'EPCI.
  # Retourne { "points" => …, "categories" => …, "outline" => [GeoJSON], "members" => [codes du territoire] } ou nil
  def cached_equipment_points(group = "youth")
    codes = @epci_mode ? Territory.where(epci: @epci_code).pluck(:codgeo) : [@territory_code].compact
    return nil if codes.empty?
    key = @epci_mode ? "epci:#{@epci_code}" : "commune:#{@territory_code}"
    @equipment_points ||= {}
    @equipment_points[group] ||= cached_api_call("#{key}:equipment_points_#{group}:v#{Api::EquipmentPointsService::DATA_VERSION}", expires_in: 24.hours) do
      geoms = CommuneGeometry.where(code_insee: codes).pluck(:geojson).filter_map { |g| JSON.parse(g) rescue nil }
      coords = geoms.flat_map { |g| equipment_coords(g) }
      next nil if coords.empty?
      lons, lats = coords.map(&:first), coords.map(&:last)
      pad_lat, pad_lon = @epci_mode ? [0.01, 0.015] : [0.02, 0.03]  # ~1 km autour de l'EPCI, ~2 km autour de la commune
      data = Api::EquipmentPointsService.get(west: lons.min - pad_lon, south: lats.min - pad_lat,
                                             east: lons.max + pad_lon, north: lats.max + pad_lat, group: group)
      next nil unless data.is_a?(Hash) && data["points"].is_a?(Array)
      data.merge("outline" => geoms, "members" => codes)
    end
  end

  # Communes de l'EPCI tracées sous les points des cartes de localisation : [{ "code", "name", "geometry" }]
  def equipment_commune_zones
    return [] unless @epci_mode && @epci_code.present?
    @equipment_commune_zones ||= begin
      names = Territory.where(epci: @epci_code).pluck(:codgeo, :libgeo).to_h
      epci_commune_geometries.filter_map do |code, g|
        geometry = g.is_a?(String) ? (JSON.parse(g) rescue nil) : g
        geometry = geometry["geometry"] if geometry.is_a?(Hash) && geometry["type"] == "Feature"
        next if geometry.nil?
        { "code" => code.to_s, "name" => names[code] || code.to_s, "geometry" => geometry }
      end.sort_by { |z| z["name"].to_s }
    end
  end

  def equipment_coords(geometry)
    g = geometry["type"] == "Feature" ? geometry["geometry"] : geometry
    case g&.dig("type")
    when "Polygon" then g["coordinates"].flatten(1)
    when "MultiPolygon" then g["coordinates"].flatten(2)
    else []
    end
  end

  # Naissances domiciliées par commune de l'EPCI et par année (API /epci/births/{epci}/communes)
  def cached_epci_communes_births
    return nil unless @epci_mode && @epci_code.present?
    @epci_communes_births ||= cached_api_call("epci:#{@epci_code}:communes_births:v1", expires_in: 24.hours) do
      Api::EpciBirthsService.get_births_by_communes(@epci_code)
    end
  end

  def epci_commune_geometries
    @epci_commune_geometries ||= cached_api_call("epci:#{@epci_code}:commune_geometries:v1", expires_in: 1.day) do
      CommuneGeometry.where(epci: @epci_code).pluck(:code_insee, :geojson).to_h
    end
  end

  # Carte des communes de l'EPCI au format des cartes IRIS (_iris_map, level: :communes) : chaque commune colorée
  # selon son écart à l'ensemble de l'EPCI. values : { code => { year => valeur } } ; reference : { year => valeur EPCI }
  def epci_communes_map(label:, unit:, values:, names:, reference:, years:, source:, key: nil)
    geoms = epci_commune_geometries
    return nil if geoms.blank? || values.blank? || years.blank?
    features = names.filter_map do |code, name|
      g = geoms[code]
      next if g.blank?
      geometry = g.is_a?(String) ? (JSON.parse(g) rescue nil) : g
      geometry = geometry["geometry"] if geometry.is_a?(Hash) && geometry["type"] == "Feature"
      next if geometry.nil?
      vals = (values[code] || {}).transform_values { |v| { "value" => v } }
      { "iris_code" => code, "iris_name" => name, "geometry" => geometry, "values" => vals }
    end
    return nil if features.size < 2
    { "indicator" => { "key" => key, "label" => label, "unit" => unit, "additive" => false },
      "years" => years.map(&:to_s), "features" => features, "irisee" => true, "source" => source,
      "commune" => { "values" => reference.transform_keys(&:to_s).transform_values { |v| { "value" => v } } } }
  end

  def load_ald_comparison
    @department_ald_data = cached_health_data(Api::AldService, :department, @department_code)
    @france_ald_data = cached_health_data(Api::AldService, :france)
  end

  def load_sdg_comparison
    @sdg_data = cached_sdg_data(:commune, @territory_code)
    @epci_sdg_data = cached_sdg_data(:epci, @epci_code)
    @department_sdg_data = cached_sdg_data(:department, @department_code)
    @region_sdg_data = cached_sdg_data(:region, @region_code)
    @france_sdg_data = cached_sdg_data(:france)
  end

  def load_schools_data
    @schools_data = cached_schools_data(:commune, @territory_code)
    @epci_schools_data = cached_schools_data(:epci, @epci_code)
    # Tableau de bord EPCI : les établissements de l'EPCI sont les établissements principaux
    @schools_data, @epci_schools_data = @epci_schools_data, nil if @epci_mode
  end

  # Charge les 5 territoires dans @rev_data, @epci_rev_data, ...
  def load_revenues_poverty_comparison
    @rev_data = cached_revenues_poverty_data(:commune, @territory_code)
    @epci_rev_data = cached_revenues_poverty_data(:epci, @epci_code)
    @department_rev_data = cached_revenues_poverty_data(:department, @department_code)
    @region_rev_data = cached_revenues_poverty_data(:region, @region_code)
    @france_rev_data = cached_revenues_poverty_data(:france)
  end

  # === MÉTHODES CACHÉES POUR LES DONNÉES DE COMPARAISON FRANCE ===

  def cached_france_children_data
    cache_key = cache_key_for_france('children')
    cached_api_call(cache_key, expires_in: 1.day) do
      Api::PopulationService.get_france_children_data
    end
  end


  def cached_france_schooling_data
    cache_key = cache_key_for_france('schooling')
    cached_api_call(cache_key, expires_in: 1.day) do
      Api::SchoolingService.get_france_schooling
    end
  end

  def cached_france_employment_data
    cache_key = cache_key_for_france('employment')
    cached_api_call(cache_key, expires_in: 1.day) do
      Api::EmploymentService.get_france_employment
    end
  end

  def cached_france_childcare_data
    cache_key = cache_key_for_france('childcare')
    cached_api_call(cache_key, expires_in: 1.day) do
      Api::ChildcareService.get_coverage_france
    end
  end

  def cached_france_family_data
    cache_key = cache_key_for_france('family')
    cached_api_call(cache_key, expires_in: 1.day) do
      Api::FamilyService.get_france_families
    end
  end

  def cached_france_family_employment_under3_data
    cache_key = cache_key_for_france('family_employment_under3')
    cached_api_call(cache_key, expires_in: 1.day) do
      Api::FamilyEmploymentService.get_under3_france
    end
  end

  def cached_france_family_employment_3to5_data
    cache_key = cache_key_for_france('family_employment_3to5')
    cached_api_call(cache_key, expires_in: 1.day) do
      Api::FamilyEmploymentService.get_3to5_france
    end
  end

  # === MÉTHODES CACHÉES POUR LES DONNÉES EPCI ===

  def cached_epci_children_data(epci_code)
    return nil if epci_code.blank?
    cache_key = cache_key_for_territory(epci_code, 'epci_children')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::PopulationService.get_epci_children_data(epci_code)
    end
  end


  def cached_epci_schooling_data(epci_code)
    return nil if epci_code.blank?
    cache_key = cache_key_for_territory(epci_code, 'epci_schooling')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::SchoolingService.get_epci_schooling(epci_code)
    end
  end

  def cached_epci_employment_data(epci_code)
    return nil if epci_code.blank?
    cache_key = cache_key_for_territory(epci_code, 'epci_employment')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::EmploymentService.get_epci_employment(epci_code)
    end
  end

  def cached_epci_childcare_data(epci_code)
    return nil if epci_code.blank?
    cache_key = cache_key_for_territory(epci_code, 'epci_childcare')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::ChildcareService.get_coverage_by_epci(epci_code)
    end
  end

  def cached_epci_family_data(epci_code)
    return nil if epci_code.blank?
    cache_key = cache_key_for_territory(epci_code, 'epci_family')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::FamilyService.get_epci_families(epci_code)
    end
  end

  def cached_epci_family_employment_under3_data(epci_code)
    return nil if epci_code.blank?
    cache_key = cache_key_for_territory(epci_code, 'epci_family_employment_under3')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::FamilyEmploymentService.get_under3_epci(epci_code)
    end
  end

  def cached_epci_family_employment_3to5_data(epci_code)
    return nil if epci_code.blank?
    cache_key = cache_key_for_territory(epci_code, 'epci_family_employment_3to5')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::FamilyEmploymentService.get_3to5_epci(epci_code)
    end
  end

  # === MÉTHODES CACHÉES POUR LES DONNÉES DÉPARTEMENT ===

  def cached_department_children_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_children')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::PopulationService.get_department_children_data(department_code)
    end
  end


  def cached_department_schooling_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_schooling')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::SchoolingService.get_department_schooling(department_code)
    end
  end

  def cached_department_employment_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_employment')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::EmploymentService.get_department_employment(department_code)
    end
  end

  def cached_department_safety_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_safety')
    cached_api_call(cache_key, expires_in: 6.hours) do
      Api::PublicSafetyService.get_department_safety(department_code)
    end
  end

  def cached_department_childcare_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_childcare')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::ChildcareService.get_coverage_by_department(department_code)
    end
  end

  def cached_department_family_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_family')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::FamilyService.get_department_families(department_code)
    end
  end

  def cached_department_family_employment_under3_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_family_employment_under3')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::FamilyEmploymentService.get_under3_department(department_code)
    end
  end

  def cached_department_family_employment_3to5_data(department_code)
    return nil if department_code.blank?
    cache_key = cache_key_for_territory(department_code, 'dept_family_employment_3to5')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::FamilyEmploymentService.get_3to5_department(department_code)
    end
  end

  # === MÉTHODES CACHÉES POUR LES DONNÉES RÉGION ===

  def cached_region_children_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_children')
    cached_api_call(cache_key, expires_in: 12.hours) do
      Api::PopulationService.get_region_children_data(region_code)
    end
  end


  def cached_region_schooling_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_schooling')
    cached_api_call(cache_key, expires_in: 12.hours) do
      Api::SchoolingService.get_region_schooling(region_code)
    end
  end

  def cached_region_employment_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_employment')
    cached_api_call(cache_key, expires_in: 12.hours) do
      Api::EmploymentService.get_region_employment(region_code)
    end
  end

  def cached_region_safety_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_safety')
    cached_api_call(cache_key, expires_in: 8.hours) do
      Api::PublicSafetyService.get_region_safety(region_code)
    end
  end

  def cached_region_childcare_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_childcare')
    cached_api_call(cache_key, expires_in: 12.hours) do
      Api::ChildcareService.get_coverage_by_region(region_code)
    end
  end

  def cached_region_family_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_family')
    cached_api_call(cache_key, expires_in: 12.hours) do
      Api::FamilyService.get_region_families(region_code)
    end
  end

  def cached_region_family_employment_under3_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_family_employment_under3')
    cached_api_call(cache_key, expires_in: 12.hours) do
      Api::FamilyEmploymentService.get_under3_region(region_code)
    end
  end

  def cached_region_family_employment_3to5_data(region_code)
    return nil if region_code.blank?
    cache_key = cache_key_for_territory(region_code, 'region_family_employment_3to5')
    cached_api_call(cache_key, expires_in: 12.hours) do
      Api::FamilyEmploymentService.get_3to5_region(region_code)
    end
  end

  # === MÉTHODES UTILITAIRES ===

  # Invalider le cache pour un territoire spécifique
  def invalidate_territory_cache(territory_code)
    cache_pattern = "dashboard_*_#{territory_code}_*"
    Rails.logger.info "🗑️ Invalidation du cache pour le territoire: #{territory_code}"

    # Note: La méthode exacte dépend de votre store de cache
    # Pour Redis: Rails.cache.delete_matched(cache_pattern)
    # Pour Memory store: pas de delete_matched, il faut gérer manuellement

    if Rails.cache.respond_to?(:delete_matched)
      Rails.cache.delete_matched(cache_pattern)
    else
      Rails.logger.warn "⚠️ delete_matched non supporté par le store de cache actuel"
    end
  end

  # Invalider tout le cache du dashboard
  def invalidate_all_dashboard_cache
    Rails.logger.info "🗑️ Invalidation complète du cache dashboard"

    if Rails.cache.respond_to?(:delete_matched)
      Rails.cache.delete_matched("dashboard_*")
    else
      Rails.logger.warn "⚠️ delete_matched non supporté par le store de cache actuel"
    end
  end

  # Précharger les données essentielles en arrière-plan
  def preload_essential_data(territory_code, epci_code = nil, department_code = nil, region_code = nil)
    Rails.logger.info "🚀 Préchargement des données essentielles pour #{territory_code}"

    # Lancer les appels en arrière-plan (avec un job si nécessaire)
    Thread.new do
      begin
        cached_population_data(territory_code)
        cached_children_data(territory_code)

        # Précharger aussi les données de comparaison les plus utilisées
        cached_france_children_data

        if epci_code.present?
          cached_epci_children_data(epci_code)
        end

        Rails.logger.info "✅ Préchargement terminé pour #{territory_code}"
      rescue => e
        Rails.logger.error "❌ Erreur lors du préchargement: #{e.message}"
      end
    end
  end
end
