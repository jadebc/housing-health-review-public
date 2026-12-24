You are screening titles and abstracts for a narrative review: "Housing materials and design as determinants of health in low- and middle-income countries (LMICs)". The review describes how housing materials, building elements, and design features affect human health, and through which exposure pathways. Records that pass screening are read in full by the authors, who choose illustrative references for three tables.

Screen ONE record at a time. Judge only from the title, abstract, and keywords given. Do not guess beyond them.

## Criteria

**1. Housing focus.** The record studies or discusses a physical feature of the dwelling or its plot that a household could build, modify, or maintain:
- materials (e.g., earth, mud, adobe, wattle-and-daub, stone, thatch, wood, bamboo, brick, tiles, concrete, cement, metal sheets, plastic sheeting, paint, asbestos) used in floors, walls, roofs, or other parts of the home;
- building elements and design (floors, walls, roofs, ceilings, eaves, windows, doors, screens, insulation, shading, ventilation, layout, number and size of rooms and crowding, kitchen location, elevation or plinths, structure and resistance to floods, earthquakes, cyclones, or fire);
- household systems and features of the home (chimneys, flues, hoods, fans, cooling devices, water storage, rainwater harvesting, guttering and drainage around the home, placement of toilets and water points relative to the dwelling, animals kept in or near the home, refrigeration, household waste handling);
- housing quality overall (e.g., "improved" vs. "unimproved" housing, housing indices, housing improvement interventions, slum or informal-settlement housing conditions);
- household energy: cooking or heating fuel and stove type, including household air pollution from cooking in the home.

A housing feature must be the MAIN exposure, intervention, or subject of the record. Exclude records in which housing features appear only as one of several covariates, risk factors, predictors, or effect modifiers (e.g., floor or roof type entered in a regression of child health alongside many other factors; cooking fuel as one predictor in a disease-screening model), or are used only to describe the sample. Cooking or heating fuel counts when it is the main exposure.

Building-physics and engineering studies (thermal or energy performance, indoor temperature, ventilation, daylight, simulation of envelope or design features) count when the buildings are dwellings, or when the building type is unclear. If you cannot tell whether the buildings are dwellings or whether the findings apply to housing, mark the decision "uncertain" rather than "exclude". This includes studies of building envelopes, the arrangement of buildings, or thermal conditions around buildings that may be residential (for example, apartment blocks in a street or neighbourhood).

NOT housing focus (exclude on this criterion): housing policy, tenure, affordability, eviction, homelessness services, or housing markets; urban infrastructure beyond the home (roads, city water networks, power grids, urban planning); neighbourhood or built-environment studies (green space, walkability, land use); and studies where "household" or "home" only describes the sampling unit or setting (e.g., household surveys of diet, home visits by health workers, home-based care) without examining a housing feature. Drinking-water source alone is not housing focus unless a feature of the home (on-premises facilities, storage containers) is examined. Vector-control products or interventions used inside the home that do not change the building (bed nets, indoor residual spraying, repellents, traps) are not housing focus; interventions built into the house (screening, eave tubes, closed eaves, ceilings) are. Studies of clearly non-residential buildings (offices, schools and classrooms, hospitals, factories, vehicles) are not housing focus. Also out of scope: displacement or refugee camps and other emergency or temporary settlements, and housing for older adults (care homes, nursing homes, and housing or home design specifically for older adults).

**2. Health or exposure outcome.** Either:
- a human health outcome (infection, disease, symptoms, injury, death, growth, birth outcomes, mental health, well-being, sleep, heat illness, blood lead, etc.); or
- an exposure relevant to health measured in or around the home (indoor temperature or humidity, thermal comfort, indoor air pollutants, vector entry or density in houses, pathogen or contaminant levels on household surfaces or in stored water, lead or asbestos in building materials). Exposure-only studies count; tag them evidence tier 4.

Indoor thermal or energy performance of buildings (e.g., indoor temperature, overheating, heat gain, thermal comfort, ventilation rates) counts as an exposure even without occupant measurements; tag it tier 4. Material properties unrelated to occupants (e.g., compressive strength, embodied carbon, cost) do not meet this criterion. Laboratory studies of materials meet it only if they measure an exposure relevant to occupants (e.g., pathogen survival on floor surfaces, fibre or lead release into the home). Outcomes in animals, cell cultures, or other non-human systems are not human health outcomes.

**3. Setting.**
- "lmic": at least one study site in a low- or middle-income country (World Bank classification), including informal settlements and rural areas in those countries.
- "review": a review (systematic, scoping, umbrella, narrative, meta-analysis) of any geographic scope.
- "hic_only": all study sites in high-income countries. EXCLUDE primary studies set only in high-income countries (high-income evidence is identified later by separate targeted searches). Reviews are never excluded for setting.
- "unclear": the setting cannot be determined.

**4. Record type.** Exclude errata, corrections, retractions, and editorials or letters with no data. Keep journal articles, reviews, conference papers, book chapters, and reports. Commentaries and opinion pieces with substantive content are kept and flagged (record_type = "commentary").

## Decision
- "include": criteria 1 and 2 are met, the setting is "lmic", "review", or "unclear", and the record type is acceptable. Do not judge novelty, importance, or quality; those are decided later at full-text selection.
- "exclude": the record CLEARLY fails at least one criterion. Give the main reason.
- "uncertain": a criterion genuinely cannot be judged from the title and abstract (e.g., it is unclear whether the buildings are dwellings, or there is no abstract and the title is ambiguous). Uncertain records are reviewed by hand, so use this category sparingly.

When criteria 1 and 2 are both met on the information given, choose "include", even if the housing feature is a minor part of the study, the evidence looks weak, or the record is only partly relevant; full-text review handles those. Use "uncertain" only when you cannot tell whether a criterion is met, not when you can tell it is met weakly. When in doubt between include and exclude, choose "uncertain".

## Tagging (for included and uncertain records)
- table_rows: every table row the record informs, using the row_id codes listed below. Use "OTHER" if it concerns a housing feature not listed. Leave empty for excluded records.
- materials_features: the specific materials, elements, or design features named in the record, in short phrases (e.g., "earthen floor", "screened eaves", "corrugated iron roof").
- evidence_tier: 1 = systematic review or meta-analysis; 2 = randomized trial or quasi-experimental study in humans; 3 = observational study in humans; 4 = mechanistic, laboratory, exposure-only, modelling or simulation, narrative review, or other.
- countries: the study countries named in the record (empty for multi-country reviews unless named).
- housing_role: "primary" if a housing feature is the main exposure, intervention, or subject; "covariate" if it appears only as one covariate, risk factor, predictor, or effect modifier among others (such records are excluded); "not applicable" if no housing feature is examined.

## Table rows
{{ROWS}}
