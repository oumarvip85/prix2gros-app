class Country {
  const Country(this.code, this.name, this.flag);
  final String code;
  final String name;
  final String flag;
}

const countries = [
  Country('CI', "Côte d'Ivoire", '🇨🇮'),
  Country('SN', 'Sénégal', '🇸🇳'),
  Country('ML', 'Mali', '🇲🇱'),
  Country('BF', 'Burkina Faso', '🇧🇫'),
  Country('GN', 'Guinée', '🇬🇳'),
  Country('GH', 'Ghana', '🇬🇭'),
  Country('TG', 'Togo', '🇹🇬'),
  Country('BJ', 'Bénin', '🇧🇯'),
  Country('NE', 'Niger', '🇳🇪'),
  Country('NG', 'Nigeria', '🇳🇬'),
  Country('CM', 'Cameroun', '🇨🇲'),
  Country('CD', 'Congo (RDC)', '🇨🇩'),
  Country('CG', 'Congo (Brazza)', '🇨🇬'),
  Country('GA', 'Gabon', '🇬🇦'),
  Country('HT', 'Haïti', '🇭🇹'),
  Country('FR', 'France', '🇫🇷'),
  Country('BE', 'Belgique', '🇧🇪'),
  Country('CH', 'Suisse', '🇨🇭'),
  Country('CA', 'Canada', '🇨🇦'),
  Country('US', 'États-Unis', '🇺🇸'),
  Country('MA', 'Maroc', '🇲🇦'),
  Country('TN', 'Tunisie', '🇹🇳'),
  Country('DZ', 'Algérie', '🇩🇿'),
  Country('MR', 'Mauritanie', '🇲🇷'),
  Country('GW', 'Guinée-Bissau', '🇬🇼'),
  Country('LR', 'Libéria', '🇱🇷'),
  Country('SL', 'Sierra Leone', '🇸🇱'),
  Country('GM', 'Gambie', '🇬🇲'),
  Country('CV', 'Cap-Vert', '🇨🇻'),
  Country('MG', 'Madagascar', '🇲🇬'),
  Country('MU', 'Maurice', '🇲🇺'),
  Country('RE', 'Réunion', '🇷🇪'),
  Country('MQ', 'Martinique', '🇲🇶'),
  Country('GP', 'Guadeloupe', '🇬🇵'),
  Country('GF', 'Guyane', '🇬🇫'),
  Country('AU', 'Australie', '🇦🇺'),
  Country('CN', 'Chine', '🇨🇳'),
  Country('OTHER', 'Autre pays', '🌍'),
];

const ciCities = [
  'Abidjan', 'Bouaké', 'Korhogo', 'Yamoussoukro', 'San-Pédro', 'Daloa', 'Man', 'Gagnoa', 'Abengourou', 'Divo',
  'Soubré', 'Bondoukou', 'Séguéla', 'Odienné', 'Ferkessédougou', 'Katiola', 'Bouaflé', 'Agboville', 'Aboisso',
  'Grand-Bassam', 'Sassandra', 'Tabou', 'Guiglo', 'Danané', 'Touba', 'Boundiali', 'Tingrela', 'Mankono', 'Béoumi',
  'Sakassou', 'Dimbokro', 'Bongouanou', 'Daoukro', "M'Bahiakro", 'Arrah', 'Bocanda', 'Tiassalé', 'Grand-Lahou',
  'Dabou', 'Jacqueville', 'Anyama', 'Adzopé', 'Alépé', 'Issia', 'Sinfra', 'Vavoua', 'Lakota', 'Bangolo', 'Biankouma',
];

const abidjanCommunes = [
  'Abobo', 'Adjamé', 'Anyama', 'Attécoubé', 'Bingerville', 'Cocody', 'Koumassi', 'Marcory', 'Plateau', 'Port-Bouët',
  'Songon', 'Treichville', 'Yopougon',
];

/// Villes proposées selon le pays ; null = saisie libre.
List<String>? citiesForCountry(String code) {
  switch (code) {
    case 'CI':
      return ciCities;
    case 'HT':
      return ['Port-au-Prince', 'Cap-Haïtien', 'Gonaïves', 'Les Cayes', 'Saint-Marc', 'Jacmel', 'Jérémie', 'Hinche', 'Fort-Liberté', 'Miragoâne'];
    case 'SN':
      return ['Dakar', 'Thiès', 'Saint-Louis', 'Ziguinchor', 'Kaolack', 'Mbour', 'Rufisque', 'Diourbel', 'Tambacounda', 'Kolda'];
    case 'ML':
      return ['Bamako', 'Sikasso', 'Mopti', 'Koutiala', 'Ségou', 'Kayes', 'Gao', 'Kidal', 'Tombouctou', 'Niono'];
    case 'BF':
      return ['Ouagadougou', 'Bobo-Dioulasso', 'Koudougou', 'Banfora', 'Ouahigouya', 'Pouytenga', 'Kaya', 'Dédougou', 'Tenkodogo', "Fada N'Gourma"];
    case 'GN':
      return ['Conakry', 'Kankan', 'Labé', 'Kindia', 'Nzérékoré', 'Mamou', 'Boké', 'Faranah', 'Siguiri', 'Kissidougou'];
    case 'FR':
      return ['Paris', 'Lyon', 'Marseille', 'Toulouse', 'Nice', 'Nantes', 'Strasbourg', 'Montpellier', 'Bordeaux', 'Lille', 'Rennes', 'Reims', 'Le Havre', 'Saint-Étienne', 'Toulon'];
    case 'BE':
      return ['Bruxelles', 'Liège', 'Anvers', 'Gand', 'Bruges'];
    case 'CA':
      return ['Montréal', 'Toronto', 'Vancouver', 'Ottawa', 'Calgary', 'Québec', 'Edmonton', 'Halifax'];
  }
  return null;
}
