-- Requires 202612120002_independent_language_catalogs.sql.
-- The Emphasis/title column is an editorial summary, not a verse quotation.
-- Correct only headlines. Never redraw or change verse text, IDs, references,
-- assigned languages, or the number of assignments.
-- Approved titles below are copied verbatim from Eng.docx, Myn.docx, Zomi.docx.
begin;
create or replace function public.admin_import_verses(records jsonb)
returns integer language plpgsql security definer set search_path='' as $$
declare r jsonb; l text; stored_language text; n integer:=0;
begin
 if not public.is_admin() then raise exception 'Administrator access required'; end if;
 if jsonb_typeof(records) is distinct from 'array' then raise exception 'Upload an array of single-language verse records.'; end if;
 if jsonb_array_length(records)>1000 then raise exception 'Upload at most 1,000 verses at a time.'; end if;
 if exists(select 1 from jsonb_array_elements(records) x group by x->>'id' having count(*)>1)
 or exists(select 1 from jsonb_array_elements(records) x group by x->>'language',lower(trim(x->>'reference')) having count(*)>1)
 then raise exception 'Duplicate verse IDs or language references in upload.'; end if;
 -- Serialize imports and keep assignment/import lock ordering consistent.
 lock table public.bible_verses in exclusive mode;
 lock table public.verse_translations in exclusive mode;
 for r in select * from jsonb_array_elements(records) loop
  l:=r->>'language';
  if l is null or l not in ('en','mm','zm') then raise exception 'Each record needs language en, mm, or zm. Use the single-language import template.'; end if;
  stored_language:=case l when 'mm' then 'my' when 'zm' then 'zom' else 'en' end;
  if coalesce(r->>'id','') !~ '^[A-Z0-9-]{3,80}$' or left(r->>'id',3)<>upper(l)||'-'
  or length(trim(coalesce(r->>'reference','')))=0 then raise exception 'Invalid verse ID or missing reference. Prefix the ID with EN-, MM-, or ZM-.'; end if;
  if length(trim(coalesce(r->>'text','')))=0 or length(trim(coalesce(r->>'highlight','')))=0 or length(trim(coalesce(r->>'source','')))=0
  then raise exception 'Missing approved text, highlight, or translation source for %',r->>'id'; end if;
  if char_length(r->>'highlight')>200 then raise exception 'Emphasis title must be 200 characters or fewer: %',r->>'id'; end if;
  if lower(trim(r->>'highlight'))=lower(trim(r->>'text')) then raise exception 'Use a short emphasis title instead of repeating the full verse: %',r->>'id'; end if;
  if exists(select 1 from public.bible_verses where id=r->>'id' and catalog_language is distinct from l)
  then raise exception 'Verse ID belongs to another catalog: %',r->>'id'; end if;
  if exists(select 1 from public.bible_verses where catalog_language=l and year=2027 and lower(trim(reference))=lower(trim(r->>'reference')) and id<>r->>'id')
  then raise exception 'Duplicate reference in % catalog: %',l,r->>'reference'; end if;
  insert into public.bible_verses(id,reference,year,active,catalog_language)
  values(r->>'id',trim(r->>'reference'),2027,false,l)
  on conflict(id) do update set reference=excluded.reference,active=false;
  insert into public.verse_translations(verse_id,language_code,full_text,highlighted_phrase,translation_source,reference)
  values(r->>'id',stored_language,r->>'text',r->>'highlight',r->>'source',trim(r->>'reference'))
  on conflict(verse_id,language_code) do update set full_text=excluded.full_text,highlighted_phrase=excluded.highlighted_phrase,translation_source=excluded.translation_source,reference=excluded.reference;
  n:=n+1;
 end loop;
 return n;
end;$$;


revoke all on function public.admin_import_verses(jsonb) from public,anon;
grant execute on function public.admin_import_verses(jsonb) to authenticated;

-- Keep the approved data and trigger changes in one statement. This correction
-- also works when the SQL Editor executes statements in separate transactions.
-- Ordinary administrator operations stay immutable.
do $correct_emphasis$
declare
 approved_titles jsonb := $approved_emphasis$
[
  {
    "id": "EN-GEN-012-002",
    "stored_language": "en",
    "full_text": "I will make you into a great nation, and I will bless you; I will make your name great, and you will be a blessing.",
    "title": "A Great Nation"
  },
  {
    "id": "EN-GEN-012-003",
    "stored_language": "en",
    "full_text": "I will bless those who bless you, and whoever curses you I will curse; and all peoples on earth will be blessed through you.",
    "title": "Blessed to Be a Blessing"
  },
  {
    "id": "EN-GEN-015-001B",
    "stored_language": "en",
    "full_text": "Do not be afraid, I am your shield, your very great reward.",
    "title": "I Am Your Shield"
  },
  {
    "id": "EN-GEN-017-002",
    "stored_language": "en",
    "full_text": "I will make my covenant between me and you and will greatly increase your numbers.",
    "title": "My Covenant with You"
  },
  {
    "id": "EN-GEN-017-006",
    "stored_language": "en",
    "full_text": "I will make you very fruitful; I will make nations of you, and kings will come from you.",
    "title": "Be Very Fruitful"
  },
  {
    "id": "EN-GEN-017-007",
    "stored_language": "en",
    "full_text": "I will establish my covenant as an everlasting covenant between me and you and your descendants after you for the generations to come, to be your God and the God of your descendants after you.",
    "title": "An Everlasting Covenant"
  },
  {
    "id": "EN-GEN-026-004",
    "stored_language": "en",
    "full_text": "I will make your descendants as numerous as the stars in the sky and will give them all these lands, and through your offspring all nations on earth will be blessed,",
    "title": "As Numerous as the Stars"
  },
  {
    "id": "EN-GEN-028-014",
    "stored_language": "en",
    "full_text": "Your descendants will be like the dust of the earth, and you will spread out to the west and to the east, to the north and to the south. All peoples on earth will be blessed through you and your offspring.",
    "title": "Blessed Generations"
  },
  {
    "id": "EN-GEN-035-011",
    "stored_language": "en",
    "full_text": "I am God Almighty; be fruitful and increase in number. A nation and a community of nations will come from you, and kings will be among your descendants.",
    "title": "Be Fruitful and Increase"
  },
  {
    "id": "EN-EXO-014-014",
    "stored_language": "en",
    "full_text": "The Lord will fight for you; you need only to be still.",
    "title": "The Lord Will Fight for You"
  },
  {
    "id": "EN-EXO-023-020",
    "stored_language": "en",
    "full_text": "See, I am sending an angel ahead of you to guard you along the way and to bring you to the place I have prepared.",
    "title": "An Angel Ahead of You"
  },
  {
    "id": "EN-EXO-023-025",
    "stored_language": "en",
    "full_text": "Worship the Lord your God, and his blessing will be on your food and water. I will take away sickness from among you.",
    "title": "I Will Take Away Sickness"
  },
  {
    "id": "EN-EXO-023-026",
    "stored_language": "en",
    "full_text": "none will miscarry or be barren in your land. I will give you a full life span.",
    "title": "A Full Life Span"
  },
  {
    "id": "EN-EXO-033-019A",
    "stored_language": "en",
    "full_text": "I will cause all my goodness to pass in front of you, and I will proclaim my name, the Lord, in your presence.",
    "title": "All My Goodness"
  },
  {
    "id": "EN-LEV-020-024",
    "stored_language": "en",
    "full_text": "“You will possess their land; I will give it to you as an inheritance, a land flowing with milk and honey.” I am the Lord your God, who has set you apart from the nations.",
    "title": "Milk and Honey"
  },
  {
    "id": "EN-LEV-026-009",
    "stored_language": "en",
    "full_text": "I will look on you with favor and make you fruitful and increase your numbers, and I will keep my covenant with you.",
    "title": "I Will Look on You with Favor"
  },
  {
    "id": "EN-LEV-026-010",
    "stored_language": "en",
    "full_text": "You will still be eating last year’s harvest when you will have to move it out to make room for the new.",
    "title": "Make Room for the New"
  },
  {
    "id": "EN-LEV-026-012",
    "stored_language": "en",
    "full_text": "I will walk among you and be your God, and you will be my people.",
    "title": "You Will Be My People"
  },
  {
    "id": "EN-DEU-007-006",
    "stored_language": "en",
    "full_text": "For you are a people holy to the Lord your God. The Lord your God has chosen you out of all the peoples on the face of the earth to be his people, his treasured possession.",
    "title": "His Treasured Possession"
  },
  {
    "id": "EN-DEU-007-013",
    "stored_language": "en",
    "full_text": "He will love you and bless you and increase your numbers. He will bless the fruit of your womb, the crops of your land-your grain, new wine and olive oil-the calves of your herds and the lambs of your flocks in the land he swore to your ancestors to give you.",
    "title": "He Will Love and Bless You"
  },
  {
    "id": "EN-DEU-007-014",
    "stored_language": "en",
    "full_text": "You will be blessed more than any other people; none of your men or women will be childless, nor will any of your livestock be without young.",
    "title": "Blessed Above All"
  },
  {
    "id": "EN-DEU-007-015",
    "stored_language": "en",
    "full_text": "The Lord will keep you free from every disease.",
    "title": "Free from Every Disease"
  },
  {
    "id": "EN-DEU-008-008-009",
    "stored_language": "en",
    "full_text": "a land with wheat and barley, vines and fig trees, pomegranates, olive oil and honey; a land where bread will not be scarce and you will lack nothing; a land where the rocks are iron and you can dig copper out of the hills.",
    "title": "You Will Lack Nothing"
  },
  {
    "id": "EN-DEU-015-006",
    "stored_language": "en",
    "full_text": "For the Lord your God will bless you as he has promised, and you will lend to many nations but will borrow from none. You will rule over many nations but none will rule over you.",
    "title": "You Will Lend and Not Borrow"
  },
  {
    "id": "EN-DEU-028-003",
    "stored_language": "en",
    "full_text": "You will be blessed in the city and blessed in the country.",
    "title": "Blessed in City and Country"
  },
  {
    "id": "EN-DEU-028-004",
    "stored_language": "en",
    "full_text": "The fruit of your womb will be blessed, and the crops of your land and the young of your livestock- the calves of your herds and the lambs of your flocks.",
    "title": "The Fruit of Your Womb"
  },
  {
    "id": "EN-DEU-028-005",
    "stored_language": "en",
    "full_text": "Your basket and your kneading trough will be blessed.",
    "title": "Your Basket Will Be Blessed"
  },
  {
    "id": "EN-DEU-028-006",
    "stored_language": "en",
    "full_text": "You will be blessed when you come in and blessed when you go out.",
    "title": "Blessed Coming and Going"
  },
  {
    "id": "EN-DEU-028-007",
    "stored_language": "en",
    "full_text": "The Lord will grant that the enemies who rise up against you will be defeated before you. They will come at you from one direction but flee from you in seven.",
    "title": "Your Enemies Will Be Defeated"
  },
  {
    "id": "EN-DEU-028-008",
    "stored_language": "en",
    "full_text": "The Lord will send a blessing on your barns and on everything you put your hand to. The Lord your God will bless you in the land he is giving you.",
    "title": "Blessed in All You Do"
  },
  {
    "id": "EN-DEU-028-010",
    "stored_language": "en",
    "full_text": "Then all the peoples on earth will see that you are called by the name of the Lord, and they will fear you.",
    "title": "Called by His Name"
  },
  {
    "id": "EN-DEU-028-011",
    "stored_language": "en",
    "full_text": "The Lord will grant you abundant prosperity in the fruit of your womb, the young of your livestock and the crops of your ground in the land he swore to your ancestors to give you.",
    "title": "Abundant Prosperity"
  },
  {
    "id": "EN-DEU-031-006",
    "stored_language": "en",
    "full_text": "Be strong and courageous. Do not be afraid or terrified because of them, for the Lord your God goes with you; he will never leave you nor forsake you.",
    "title": "Be Strong and Courageous"
  },
  {
    "id": "EN-DEU-031-008",
    "stored_language": "en",
    "full_text": "The Lord himself goes before you and will be with you; he will never leave you nor forsake you. Do not be afraid; do not be discouraged.",
    "title": "The Lord Goes Before You"
  },
  {
    "id": "EN-DEU-033-027",
    "stored_language": "en",
    "full_text": "The eternal God is your refuge, and underneath are the everlasting arms. He will drive out your enemies before you.",
    "title": "Everlasting Arms"
  },
  {
    "id": "EN-JOS-001-005",
    "stored_language": "en",
    "full_text": "No one will be able to stand against you all the days of your life. As I was with Moses, so I will be with you; I will never leave you nor forsake you.",
    "title": "I Will Never Leave You"
  },
  {
    "id": "EN-JOS-001-009",
    "stored_language": "en",
    "full_text": "Have I not commanded you? Be strong and courageous. Do not be afraid; do not be discouraged, for the Lord your God will be with you wherever you go.",
    "title": "God Is with You Wherever You Go"
  },
  {
    "id": "EN-JOS-023-005",
    "stored_language": "en",
    "full_text": "The Lord your God himself will push them out for your sake. He will drive them out before you, and you will take possession of their land, as the Lord your God promised you.",
    "title": "The Lord Will Drive Them Out"
  },
  {
    "id": "EN-1CH-017-008",
    "stored_language": "en",
    "full_text": "I have been with you wherever you have gone, and I have cut off all your enemies from before you. Now I will make your name like the names of the greatest men on earth.",
    "title": "I Have Been with You"
  },
  {
    "id": "EN-JOB-008-007",
    "stored_language": "en",
    "full_text": "Though thy beginning was small, yet thy latter end should greatly increase.",
    "title": "A Greater Ending"
  },
  {
    "id": "EN-JOB-011-016",
    "stored_language": "en",
    "full_text": "You will surely forget your trouble, recalling it only as waters gone by.",
    "title": "Trouble Like Waters Gone By"
  },
  {
    "id": "EN-JOB-011-017",
    "stored_language": "en",
    "full_text": "Life will be brighter than noonday, and darkness will become like morning.",
    "title": "Brighter Than Noonday"
  },
  {
    "id": "EN-JOB-011-018",
    "stored_language": "en",
    "full_text": "You will be secure, because there is hope; you will look about you and take your rest in safety.",
    "title": "There Is Hope"
  },
  {
    "id": "EN-JOB-011-019",
    "stored_language": "en",
    "full_text": "You will lie down, with no one to make you afraid, and many will court your favor.",
    "title": "Rest without Fear"
  },
  {
    "id": "EN-PSA-002-008",
    "stored_language": "en",
    "full_text": "Ask me, and I will make the nations your inheritance, the ends of the earth your possession.",
    "title": "The Nations Your Inheritance"
  },
  {
    "id": "EN-PSA-020-004",
    "stored_language": "en",
    "full_text": "May he give you the desire of your heart and make all your plans succeed.",
    "title": "The Desire of Your Heart"
  },
  {
    "id": "EN-PSA-027-014",
    "stored_language": "en",
    "full_text": "Wait for the Lord; be strong and take heart and wait for the Lord.",
    "title": "Wait for the Lord"
  },
  {
    "id": "EN-PSA-029-011",
    "stored_language": "en",
    "full_text": "The Lord gives strength to his people; the Lord blesses his people with peace.",
    "title": "Strength and Peace"
  },
  {
    "id": "EN-PSA-032-008",
    "stored_language": "en",
    "full_text": "I will instruct you and teach you in the way you should go; I will counsel you with my loving eye on you.",
    "title": "I Will Teach You"
  },
  {
    "id": "EN-PSA-034-007",
    "stored_language": "en",
    "full_text": "The angel of the Lord encamps around those who fear him, and he delivers them.",
    "title": "The Angel of the Lord"
  },
  {
    "id": "EN-PSA-034-010",
    "stored_language": "en",
    "full_text": "The lions may grow weak and hungry, but those who seek the Lord lack no good thing.",
    "title": "Lack No Good Thing"
  },
  {
    "id": "EN-PSA-037-004",
    "stored_language": "en",
    "full_text": "Take delight in the Lord, and he will give you the desires of your heart.",
    "title": "Delight in the Lord"
  },
  {
    "id": "EN-PSA-037-005",
    "stored_language": "en",
    "full_text": "Commit your way to the Lord; trust in him and he will do this:",
    "title": "Commit Your Way"
  },
  {
    "id": "EN-PSA-037-006",
    "stored_language": "en",
    "full_text": "He will make your righteous reward shine like the dawn, your vindication like the noonday sun.",
    "title": "Shine Like the Dawn"
  },
  {
    "id": "EN-PSA-037-018",
    "stored_language": "en",
    "full_text": "The blameless spend their days under the Lord’s care, and their inheritance will endure forever.",
    "title": "An Enduring Inheritance"
  },
  {
    "id": "EN-PSA-037-034",
    "stored_language": "en",
    "full_text": "Hope in the Lord and keep his way. He will exalt you to inherit the land;",
    "title": "Hope in the Lord"
  },
  {
    "id": "EN-PSA-055-022",
    "stored_language": "en",
    "full_text": "Cast your cares on the Lord and he will sustain you; he will never let the righteous be shaken.",
    "title": "He Will Sustain You"
  },
  {
    "id": "EN-PSA-081-010",
    "stored_language": "en",
    "full_text": "I am the Lord your God, who brought you up out of Egypt. Open wide your mouth and I will fill it.",
    "title": "Open Wide Your Mouth"
  },
  {
    "id": "EN-PSA-081-016",
    "stored_language": "en",
    "full_text": "But you would be fed with the finest of wheat; with honey from the rock I would satisfy you.",
    "title": "Honey from the Rock"
  },
  {
    "id": "EN-PSA-089-021",
    "stored_language": "en",
    "full_text": "My hand will sustain him; surely my arm will strengthen him.",
    "title": "My Hand Will Sustain Him"
  },
  {
    "id": "EN-PSA-089-022",
    "stored_language": "en",
    "full_text": "The enemy will not get the better of him; the wicked will not oppress him.",
    "title": "The Enemy Will Not Prevail"
  },
  {
    "id": "EN-PSA-089-023",
    "stored_language": "en",
    "full_text": "I will crush his foes before him and strike down his adversaries.",
    "title": "Victory over Adversaries"
  },
  {
    "id": "EN-PSA-089-024",
    "stored_language": "en",
    "full_text": "My faithful love will be with him, and through my name his horn will be exalted.",
    "title": "My Faithful Love"
  },
  {
    "id": "EN-PSA-089-028",
    "stored_language": "en",
    "full_text": "I will maintain my love to him forever, and my covenant with him will never fail.",
    "title": "My Covenant Will Never Fail"
  },
  {
    "id": "EN-PSA-091-004",
    "stored_language": "en",
    "full_text": "He will cover you with his feathers, and under his wings you will find refuge; his faithfulness will be your shield and rampart.",
    "title": "Under His Wings"
  },
  {
    "id": "EN-PSA-091-011",
    "stored_language": "en",
    "full_text": "For he will command his angels concerning you to guard you in all your ways;",
    "title": "Guarded in All Your Ways"
  },
  {
    "id": "EN-PSA-091-016",
    "stored_language": "en",
    "full_text": "With long life I will satisfy him and show him my salvation.",
    "title": "Long Life and Salvation"
  },
  {
    "id": "EN-PSA-103-005",
    "stored_language": "en",
    "full_text": "who satisfies your desires with good things so that your youth is renewed like the eagle’s.",
    "title": "Renewed Like the Eagle"
  },
  {
    "id": "EN-PSA-103-013",
    "stored_language": "en",
    "full_text": "As a father has compassion on his children, so the Lord has compassion on those who fear him.",
    "title": "A Father's Compassion"
  },
  {
    "id": "EN-PSA-115-014",
    "stored_language": "en",
    "full_text": "May the Lord cause you to flourish, both you and your children.",
    "title": "May You Flourish"
  },
  {
    "id": "EN-PSA-115-015",
    "stored_language": "en",
    "full_text": "May you be blessed by the Lord, the Maker of heaven and earth.",
    "title": "Blessed by the Creator"
  },
  {
    "id": "EN-PSA-121-003",
    "stored_language": "en",
    "full_text": "He will not let your foot slip- he who watches over you will not slumber;",
    "title": "He Will Not Let Your Foot Slip"
  },
  {
    "id": "EN-PSA-121-005",
    "stored_language": "en",
    "full_text": "The Lord watches over you- the Lord is your shade at your right hand;",
    "title": "The Lord Watches over You"
  },
  {
    "id": "EN-PSA-121-006",
    "stored_language": "en",
    "full_text": "The sun will not harm you by day, nor the moon by night.",
    "title": "Protected Day and Night"
  },
  {
    "id": "EN-PSA-121-007",
    "stored_language": "en",
    "full_text": "The Lord will keep you from all harm—he will watch over your life;",
    "title": "Kept from All Harm"
  },
  {
    "id": "EN-PSA-121-008",
    "stored_language": "en",
    "full_text": "The Lord will watch over your coming and going both now and forevermore.",
    "title": "Now and Forevermore"
  },
  {
    "id": "EN-PSA-126-003",
    "stored_language": "en",
    "full_text": "The Lord has done great things for us, and we are filled with joy.",
    "title": "Great Things for Us"
  },
  {
    "id": "EN-PSA-128-002",
    "stored_language": "en",
    "full_text": "You will eat the fruit of your labor; blessings and prosperity will be yours.",
    "title": "The Fruit of Your Labor"
  },
  {
    "id": "EN-PSA-128-005",
    "stored_language": "en",
    "full_text": "May the Lord bless you from Zion; may you see the prosperity of Jerusalem all the days of your life.",
    "title": "Blessed from Zion"
  },
  {
    "id": "EN-PSA-145-009",
    "stored_language": "en",
    "full_text": "The Lord is good to all; he has compassion on all he has made.",
    "title": "The Lord Is Good to All"
  },
  {
    "id": "EN-PRO-003-023",
    "stored_language": "en",
    "full_text": "Then you will go on your way in safety, and your foot will not stumble.",
    "title": "Go on Your Way in Safety"
  },
  {
    "id": "EN-PRO-003-026",
    "stored_language": "en",
    "full_text": "for the Lord will be at your side and will keep your foot from being snared.",
    "title": "The Lord at Your Side"
  },
  {
    "id": "EN-PRO-008-017",
    "stored_language": "en",
    "full_text": "I love those who love me, and those who seek me find me.",
    "title": "Those Who Seek Me Find Me"
  },
  {
    "id": "EN-PRO-008-019",
    "stored_language": "en",
    "full_text": "My fruit is better than fine gold; what I yield surpasses choice silver.",
    "title": "Better Than Fine Gold"
  },
  {
    "id": "EN-PRO-008-021",
    "stored_language": "en",
    "full_text": "bestowing a rich inheritance on those who love me and making their treasuries full.",
    "title": "A Rich Inheritance"
  },
  {
    "id": "EN-PRO-009-011",
    "stored_language": "en",
    "full_text": "For through wisdom your days will be many, and years will be added to your life.",
    "title": "Years Added to Your Life"
  },
  {
    "id": "EN-ISA-030-021",
    "stored_language": "en",
    "full_text": "Whether you turn to the right or to the left, your ears will hear a voice behind you, saying, “This is the way; walk in it.”",
    "title": "This Is the Way"
  },
  {
    "id": "EN-ISA-040-031",
    "stored_language": "en",
    "full_text": "but those who hope in the Lord will renew their strength. They will soar on wings like eagles; they will run and not grow weary, they will walk and not be faint.",
    "title": "Renew Your Strength"
  },
  {
    "id": "EN-ISA-041-010",
    "stored_language": "en",
    "full_text": "So do not fear, for I am with you; do not be dismayed, for I am your God. I will strengthen you and help you; I will uphold you with my righteous right hand.",
    "title": "I Will Strengthen You"
  },
  {
    "id": "EN-ISA-041-011",
    "stored_language": "en",
    "full_text": "All who rage against you will surely be ashamed and disgraced; those who oppose you will be as nothing and perish.",
    "title": "Your Opponents Will Perish"
  },
  {
    "id": "EN-ISA-041-012",
    "stored_language": "en",
    "full_text": "Though you search for your enemies, you will not find them. Those who wage war against you will be as nothing at all.",
    "title": "Your Enemies Will Be as Nothing"
  },
  {
    "id": "EN-ISA-041-013",
    "stored_language": "en",
    "full_text": "For I am the Lord your God who takes hold of your right hand and says to you, Do not fear; I will help you.",
    "title": "Do Not Fear; I Will Help You"
  },
  {
    "id": "EN-ISA-042-006",
    "stored_language": "en",
    "full_text": "I, the Lord, have called you in righteousness; I will take hold of your hand. I will keep you and will make you to be a covenant for the people and a light for the Gentiles,",
    "title": "Called in Righteousness"
  },
  {
    "id": "EN-ISA-043-002",
    "stored_language": "en",
    "full_text": "When you pass through the waters, I will be with you; and when you pass through the rivers, they will not sweep over you. When you walk through the fire, you will not be burned; the flames will not set you ablaze.",
    "title": "Through the Waters"
  },
  {
    "id": "EN-ISA-043-019",
    "stored_language": "en",
    "full_text": "See, I am doing a new thing! Now it springs up; do you not perceive it? I am making a way in the wilderness and streams in the wasteland.",
    "title": "A New Thing"
  },
  {
    "id": "EN-ISA-044-003",
    "stored_language": "en",
    "full_text": "For I will pour water on the thirsty land, and streams on the dry ground; I will pour out my Spirit on your offspring, and my blessing on your descendants.",
    "title": "I Will Pour Out My Spirit"
  },
  {
    "id": "EN-ISA-045-002",
    "stored_language": "en",
    "full_text": "I will go before you and will level the mountains; I will break down gates of bronze and cut through bars of iron.",
    "title": "I Will Go Before You"
  },
  {
    "id": "EN-ISA-049-015",
    "stored_language": "en",
    "full_text": "Can a mother forget the baby at her breast and have no compassion on the child she has borne? Though she may forget, I will not forget you!",
    "title": "I Will Not Forget You"
  },
  {
    "id": "EN-ISA-049-016",
    "stored_language": "en",
    "full_text": "See, I have engraved you on the palms of my hands; your walls are ever before me.",
    "title": "Engraved on My Hands"
  },
  {
    "id": "EN-ISA-054-002",
    "stored_language": "en",
    "full_text": "Enlarge the place of your tent, stretch your tent curtains wide, do not hold back; lengthen your cords, strengthen your stakes.",
    "title": "Enlarge Your Tent"
  },
  {
    "id": "EN-ISA-054-003",
    "stored_language": "en",
    "full_text": "For you will spread out to the right and to the left; your descendants will dispossess nations and settle in their desolate cities.",
    "title": "Spread Out"
  },
  {
    "id": "EN-ISA-054-010",
    "stored_language": "en",
    "full_text": "Though the mountains be shaken and the hills be removed, yet my unfailing love for you will not be shaken nor my covenant of peace be removed, says the Lord, who has compassion on you.",
    "title": "Unfailing Love"
  },
  {
    "id": "EN-ISA-054-013",
    "stored_language": "en",
    "full_text": "All your children will be taught by the Lord, and great will be their peace.",
    "title": "Great Will Be Their Peace"
  },
  {
    "id": "EN-ISA-054-014",
    "stored_language": "en",
    "full_text": "In righteousness you will be established: Tyranny will be far from you; you will have nothing to fear. Terror will be far removed; it will not come near you.",
    "title": "Established in Righteousness"
  },
  {
    "id": "EN-ISA-054-015",
    "stored_language": "en",
    "full_text": "If anyone does attack you, it will not be my doing; whoever attacks you will surrender to you.",
    "title": "Your Attackers Will Surrender"
  },
  {
    "id": "EN-ISA-054-017",
    "stored_language": "en",
    "full_text": "no weapon forged against you will prevail, and you will refute every tongue that accuses you. This is the heritage of the servants of the Lord, and this is their vindication from me, declares the Lord.",
    "title": "No Weapon Will Prevail"
  },
  {
    "id": "EN-ISA-055-005",
    "stored_language": "en",
    "full_text": "Surely you will summon nations you know not, and nations you do not know will come running to you, because of the Lord your God, the Holy One of Israel, for he has endowed you with splendor.",
    "title": "Endowed with Splendor"
  },
  {
    "id": "EN-ISA-058-011",
    "stored_language": "en",
    "full_text": "The Lord will guide you always; he will satisfy your needs in a sun-scorched land and will strengthen your frame. You will be like a well-watered garden, like a spring whose waters never fail.",
    "title": "The Lord Will Guide You"
  },
  {
    "id": "EN-ISA-058-012",
    "stored_language": "en",
    "full_text": "Your people will rebuild the ancient ruins and will raise up the age-old foundations; you will be called Repairer of Broken Walls, Restorer of Streets with Dwellings.",
    "title": "Rebuild the Ancient Ruins"
  },
  {
    "id": "EN-ISA-060-001",
    "stored_language": "en",
    "full_text": "Arise, shine, for your light has come, and the glory of the Lord rises upon you.",
    "title": "Arise and Shine"
  },
  {
    "id": "EN-ISA-060-002",
    "stored_language": "en",
    "full_text": "See, darkness covers the earth and thick darkness is over the peoples, but the Lord rises upon you and his glory appears over you.",
    "title": "His Glory Appears over You"
  },
  {
    "id": "EN-ISA-060-003",
    "stored_language": "en",
    "full_text": "Nations will come to your light, and kings to the brightness of your dawn.",
    "title": "Nations Will Come to Your Light"
  },
  {
    "id": "EN-ISA-060-005",
    "stored_language": "en",
    "full_text": "Then you will look and be radiant, your heart will throb and swell with joy; the wealth on the seas will be brought to you, to you the riches of the nations will come.",
    "title": "Radiant with Joy"
  },
  {
    "id": "EN-ISA-060-018",
    "stored_language": "en",
    "full_text": "No longer will violence be heard in your land, nor ruin or destruction within your borders, but you will call your walls Salvation and your gates Praise.",
    "title": "Walls of Salvation"
  },
  {
    "id": "EN-ISA-060-019",
    "stored_language": "en",
    "full_text": "The sun will no more be your light by day, nor will the brightness of the moon shine on you, for the Lord will be your everlasting light, and your God will be your glory.",
    "title": "Your Everlasting Light"
  },
  {
    "id": "EN-ISA-060-020",
    "stored_language": "en",
    "full_text": "Your sun will never set again, and your moon will wane no more; the Lord will be your everlasting light, and your days of sorrow will end.",
    "title": "Your Sorrow Will End"
  },
  {
    "id": "EN-ISA-062-003",
    "stored_language": "en",
    "full_text": "You will be a crown of splendor in the Lord’s hand, a royal diadem in the hand of your God.",
    "title": "A Crown of Splendor"
  },
  {
    "id": "EN-ISA-065-022",
    "stored_language": "en",
    "full_text": "No longer will they build houses and others live in them, or plant and others eat. For as the days of a tree, so will be the days of my people; my chosen ones will long enjoy the work of their hands.",
    "title": "Enjoy the Work of Your Hands"
  },
  {
    "id": "EN-ISA-065-023",
    "stored_language": "en",
    "full_text": "They will not labor in vain, nor will they bear children doomed to misfortune; for they will be a people blessed by the Lord, they and their descendants with them.",
    "title": "Not Labor in Vain"
  },
  {
    "id": "EN-ISA-065-024",
    "stored_language": "en",
    "full_text": "Before they call I will answer; while they are still speaking I will hear.",
    "title": "Before They Call, I Will Answer"
  },
  {
    "id": "EN-JER-015-020",
    "stored_language": "en",
    "full_text": "I will make you a wall to this people, a fortified wall of bronze; they will fight against you but will not overcome you, for I am with you to rescue and save you, declares the Lord.",
    "title": "I Am with You to Rescue You"
  },
  {
    "id": "EN-JER-017-007",
    "stored_language": "en",
    "full_text": "But blessed is the one who trusts in the Lord, whose confidence is in him.",
    "title": "Blessed Is the One Who Trusts"
  },
  {
    "id": "EN-JER-029-011",
    "stored_language": "en",
    "full_text": "For I know the plans I have for you, declares the Lord, plans to prosper you and not to harm you, plans to give you hope and a future.",
    "title": "Hope and a Future"
  },
  {
    "id": "EN-JER-031-003",
    "stored_language": "en",
    "full_text": "The Lord appeared to us in the past, saying: I have loved you with an everlasting love; I have drawn you with unfailing kindness.",
    "title": "Everlasting Love"
  },
  {
    "id": "EN-JER-032-040",
    "stored_language": "en",
    "full_text": "I will make an everlasting covenant with them: I will never stop doing good to them, and I will inspire them to fear me, so that they will never turn away from me.",
    "title": "I Will Never Stop Doing Good"
  },
  {
    "id": "EN-JER-033-003",
    "stored_language": "en",
    "full_text": "‘Call to me and I will answer you and tell you great and unsearchable things you do not know.’",
    "title": "Call to Me"
  },
  {
    "id": "EN-LAM-003-025",
    "stored_language": "en",
    "full_text": "The Lord is good to those whose hope is in him, to the one who seeks him;",
    "title": "The Lord Is Good to Those Who Hope"
  },
  {
    "id": "EN-EZK-034-026",
    "stored_language": "en",
    "full_text": "I will make them and the places surrounding my hill a blessing. I will send down showers in season; there will be showers of blessing.",
    "title": "Showers of Blessing"
  },
  {
    "id": "EN-NAM-001-007",
    "stored_language": "en",
    "full_text": "The Lord is good, a refuge in times of trouble. He cares for those who trust in him.",
    "title": "A Refuge in Trouble"
  },
  {
    "id": "EN-ZEP-003-017",
    "stored_language": "en",
    "full_text": "The Lord your God is with you, the Mighty Warrior who saves. He will take great delight in you; in his love he will no longer rebuke you, but will rejoice over you with singing.",
    "title": "The Mighty Warrior Who Saves"
  },
  {
    "id": "EN-MAT-006-033",
    "stored_language": "en",
    "full_text": "But seek first his kingdom and his righteousness, and all these things will be given to you as well.",
    "title": "Seek First His Kingdom"
  },
  {
    "id": "EN-MAT-007-007",
    "stored_language": "en",
    "full_text": "Ask and it will be given to you; seek and you will find; knock and the door will be opened to you.",
    "title": "Ask, Seek, Knock"
  },
  {
    "id": "EN-MAT-011-028",
    "stored_language": "en",
    "full_text": "Come to me, all you who are weary and burdened, and I will give you rest.",
    "title": "I Will Give You Rest"
  },
  {
    "id": "EN-MAT-019-026",
    "stored_language": "en",
    "full_text": "with man this is impossible, but with God all things are possible.",
    "title": "All Things Are Possible"
  },
  {
    "id": "EN-MAT-021-022",
    "stored_language": "en",
    "full_text": "If you believe, you will receive whatever you ask for in prayer.",
    "title": "Believe and Receive"
  },
  {
    "id": "EN-MRK-011-024",
    "stored_language": "en",
    "full_text": "Therefore I tell you, whatever you ask for in prayer, believe that you have received it, and it will be yours.",
    "title": "Believe You Have Received"
  },
  {
    "id": "EN-LUK-011-009",
    "stored_language": "en",
    "full_text": "So I say to you: Ask and it will be given to you: seek and you will find; knock and the door will be opened to you.",
    "title": "The Door Will Be Opened"
  },
  {
    "id": "EN-LUK-012-007",
    "stored_language": "en",
    "full_text": "Indeed, the very hairs of your head are all numbered. Don’t be afraid; you are worth more than many sparrows.",
    "title": "Worth More Than Sparrows"
  },
  {
    "id": "EN-JHN-001-016",
    "stored_language": "en",
    "full_text": "Out of his fullness we have all received grace in place of grace already given.",
    "title": "Grace upon Grace"
  },
  {
    "id": "EN-JHN-011-040",
    "stored_language": "en",
    "full_text": "Did I not tell you that if you believe, you will see the glory of God.",
    "title": "See the Glory of God"
  },
  {
    "id": "EN-JHN-014-001",
    "stored_language": "en",
    "full_text": "Do not let your hearts be troubled. You believe in God; believe also in me.",
    "title": "Do Not Let Your Hearts Be Troubled"
  },
  {
    "id": "EN-JHN-014-013",
    "stored_language": "en",
    "full_text": "And I will do whatever you ask in my name, so that the Father may be glorified in the Son.",
    "title": "Ask in My Name"
  },
  {
    "id": "EN-JHN-014-027",
    "stored_language": "en",
    "full_text": "Peace I leave with you; my peace I give you. I do not give to you as the world gives. Do not let your hearts be troubled and do not be afraid.",
    "title": "My Peace I Give You"
  },
  {
    "id": "EN-JHN-015-007",
    "stored_language": "en",
    "full_text": "If you remain in me and my words remain in you, ask whatever you wish, and it will be done for you.",
    "title": "Remain in Me"
  },
  {
    "id": "EN-ACT-016-031",
    "stored_language": "en",
    "full_text": "“Believe in the Lord Jesus, and you will be saved- you and your household.”",
    "title": "You and Your Household"
  },
  {
    "id": "EN-ROM-008-028",
    "stored_language": "en",
    "full_text": "And we know that in all things God works for the good of those who love him, who have been called according to his purpose.",
    "title": "God Works for Good"
  },
  {
    "id": "EN-ROM-008-032",
    "stored_language": "en",
    "full_text": "He who did not spare his own Son, but gave him up for us all-how will he not also, along with him, graciously give us all things?",
    "title": "Graciously Give Us All Things"
  },
  {
    "id": "EN-1CO-002-009",
    "stored_language": "en",
    "full_text": "However, as it is written: “What no eye has seen, what no ear has heard, and what no human mind has conceived” the things God has prepared for those who love him.",
    "title": "What God Has Prepared"
  },
  {
    "id": "EN-2CO-006-018",
    "stored_language": "en",
    "full_text": "I will be a Father to you, and you will be my sons and daughters, says the Lord Almighty.",
    "title": "I Will Be a Father to You"
  },
  {
    "id": "EN-2CO-009-010",
    "stored_language": "en",
    "full_text": "Now he who supplies seed to the sower and bread for food will also supply and increase your store of seed and will enlarge the harvest of your righteousness.",
    "title": "A Harvest of Righteousness"
  },
  {
    "id": "EN-EPH-002-010",
    "stored_language": "en",
    "full_text": "For we are God’s handiwork, created in Christ Jesus to do good works, which God prepared in advance for us to do.",
    "title": "God's Handiwork"
  },
  {
    "id": "EN-PHP-004-006",
    "stored_language": "en",
    "full_text": "Do not be anxious about anything, but in every situation, by prayer and petition, with thanksgiving, present your requests to God.",
    "title": "Do Not Be Anxious"
  },
  {
    "id": "EN-PHP-004-007",
    "stored_language": "en",
    "full_text": "And the peace of God, which transcends all understanding, will guard your hearts and your minds in Christ Jesus.",
    "title": "Peace Beyond Understanding"
  },
  {
    "id": "EN-PHP-004-019",
    "stored_language": "en",
    "full_text": "And my God will meet all your needs according to the riches of his glory in Christ Jesus.",
    "title": "God Will Meet All Your Needs"
  },
  {
    "id": "EN-2TH-003-003",
    "stored_language": "en",
    "full_text": "But the Lord is faithful, and he will strengthen you and protect you from the evil one.",
    "title": "The Lord Is Faithful"
  },
  {
    "id": "EN-HEB-010-023",
    "stored_language": "en",
    "full_text": "Let us hold unswervingly to the hope we profess, for he who promised is faithful.",
    "title": "Hold on to Hope"
  },
  {
    "id": "EN-1PE-002-009",
    "stored_language": "en",
    "full_text": "But you are a chosen people, a royal priesthood, a holy nation, God’s special possession, that you may declare the praises of him who called you out of darkness into his wonderful light.",
    "title": "A Chosen People"
  },
  {
    "id": "MM-GEN-012-002",
    "stored_language": "my",
    "full_text": "ငါသည် သင့် ကို လူမျိုး ကြီး ဖြစ် စေမည်။ ငါ ကောင်းကြီး ပေး၍ သင် ၏နာမ ကို ကြီးမြတ် စေမည်။ သင် သည် ကောင်းကြီး ခံရသောသူဖြစ် လိမ့်မည်။",
    "title": "ကြီးမြတ်သောလူမျိုး ဖြစ်စေမည်"
  },
  {
    "id": "MM-GEN-012-003",
    "stored_language": "my",
    "full_text": "သင့် ကို ကောင်းကြီး ပေးသောသူကို ငါကောင်းကြီး ပေးမည်။ သင့် ကို ကျိန်ဆဲ သောသူကို ငါကျိန်ဆဲ မည်။ သင် အားဖြင့် လည်း လူမျိုး အပေါင်း တို့သည် ကောင်းကြီး မင်္ဂလာကို ခံရကြလိမ့်မည်ဟု မိန့်တော်မူ၏။",
    "title": "သင့်ကို ကောင်းချီးပေးသူတို့ကို ကောင်းချီးပေးမည်"
  },
  {
    "id": "MM-GEN-015-001B",
    "stored_language": "my",
    "full_text": "မ စိုးရိမ် နှင့်။ ငါ သည် သင် ၏ အကွယ် အကာဖြစ်၏။ သင် ၏အကျိုး သည် အလွန် ကြီး လှ၏ဟု မိန့် တော်မူလျှင်၊",
    "title": "မကြောက်နှင့်၊ ငါသည် သင်၏ဒိုင်းလွှားဖြစ်၏"
  },
  {
    "id": "MM-GEN-017-002",
    "stored_language": "my",
    "full_text": "ငါ ၏ ပဋိညာဉ် ကို သင် နှင့် ငါပြု မည်။ သင့် ကို ငါအလွန် များပြား စေမည်ဟု မိန့် တော်မူ၏။",
    "title": "သင်နှင့် ငါ၏ပဋိညာဉ်ကို တည်စေမည်"
  },
  {
    "id": "MM-GEN-017-006",
    "stored_language": "my",
    "full_text": "ငါသည် သင့် ကို အလွန် ပွား များစေမည်။ သင် အားဖြင့်လူအမျိုးမျိုးတို့ကို ဖြစ် စေမည်။ သင် ၏ အမျိုးအနွှယ် ၌ လည်း ရှင်ဘုရင် ဖြစ် ရကြလိမ့်မည်။",
    "title": "အလွန်ပွားများစေမည်"
  },
  {
    "id": "MM-GEN-017-007",
    "stored_language": "my",
    "full_text": "ငါသည်သင်၏ဘုရား၊ သင့် နောက် ၌ သင့် အမျိုးအနွယ် ၏ ဘုရား ဖြစ်မည်ဟု၊ သင် နှင့် သင် ၏ အမျိုးအနွှယ် အစဉ် အဆက်တို့၌ ၊ ငါ့ ပဋိညာဉ် ကို ထာဝရ ပဋိညာဉ် ဖြစ် စေမည်။",
    "title": "ထာဝရပဋိညာဉ်"
  },
  {
    "id": "MM-GEN-026-004B",
    "stored_language": "my",
    "full_text": "သင် ၏အမျိုးအနွယ် အားဖြင့် လည်း ၊ လူမျိုး အပေါင်း တို့သည် ကောင်းကြီး မင်္ဂလာကို ခံရကြလိမ့်မည်။",
    "title": "သင့်အမျိုးအနွယ်အားဖြင့် လူမျိုးအပေါင်းတို့ ကောင်းချီးခံရမည်"
  },
  {
    "id": "MM-GEN-028-014B",
    "stored_language": "my",
    "full_text": "သင်နှင့်သင် ၏အမျိုးအနွယ် အားဖြင့် လူမျိုး အပေါင်း တို့သည် ကောင်းကြီး မင်္ဂလာကို ခံကြရလိမ့်မည်။",
    "title": "သင်နှင့် သင့်အမျိုးအနွယ်အားဖြင့် လူမျိုးအပေါင်းတို့ ကောင်းချီးခံရမည်"
  },
  {
    "id": "MM-GEN-035-011",
    "stored_language": "my",
    "full_text": "တဖန် ဘုရားသခင် က၊ ငါ သည် အနန္တ တန်ခိုးရှင်ဘုရား သခင်ဖြစ်၏။ တိုးပွါး များပြားလော့။ လူ တမျိုး မက၊ အမျိုးမျိုးတို့သည် သင် ၌ ဖြစ် ကြလိမ့်မည်။ ရှင် ဘုရင်တို့သည် သင် ၏ အမျိုးအနွယ်၌ ဖြစ် ကြလိမ့်မည်။",
    "title": "ငါသည် အနန္တတန်ခိုးရှင် ဘုရားသခင်ဖြစ်၏"
  },
  {
    "id": "MM-EXO-014-014",
    "stored_language": "my",
    "full_text": "သင် တို့ဘက် ၌ ထာဝရဘုရား သည် စစ်တိုက် တော်မူလိမ့်မည်။ သင် တို့သည် ငြိမ်ဝပ် စွာနေရကြမည်ဟု လူ များတို့အား ဆို ၏။",
    "title": "ထာဝရဘုရားသည် သင့်အဖို့ တိုက်ခိုက်မည်"
  },
  {
    "id": "MM-EXO-023-020",
    "stored_language": "my",
    "full_text": "ကြည့်ရှု လော့။ လမ်း ခရီး၌ သင့် ကို စောင့်ရှောက် ၍ ၊ ငါပြင်ဆင် နှင့်သော အရပ် သို့ ပို့ စေခြင်းငှာ ၊ ကောင်းကင်တမန် ကို သင့် ရှေ့ ၌ ငါ စေလွှတ် ၏။",
    "title": "သင့်ကို စောင့်ရှောက်ရန် ကောင်းကင်တမန်ကို စေလွှတ်မည်"
  },
  {
    "id": "MM-EXO-023-025",
    "stored_language": "my",
    "full_text": "သင် တို့၏ဘုရား သခင်ထာဝရဘုရား ကို ဝတ်ပြု ရမည်။ သင် ၏မုန့် ကို၎င်း ၊ ရေ ကို၎င်း၊ ကောင်းကြီး ပေး တော်မူမည်။ အနာရောဂါ ကိုလည်း သင် ၏အထဲ က နှုတ်ယူ ပယ်ရှားတော်မူမည်။",
    "title": "ထာဝရဘုရားကို ဝတ်ပြုလော့"
  },
  {
    "id": "MM-EXO-023-026",
    "stored_language": "my",
    "full_text": "သင် ၏ပြည် တွင် ကိုယ်ဝန် ပျက်သော သတ္တဝါ၊ မြုံ သောသတ္တဝါနှင့် ကင်းလွတ် လိမ့်မည်။ သင် ၏အသက် တန်း ကို ငါစုံလင် စေမည်။",
    "title": "သားပျက်ခြင်းနှင့် မြုံခြင်း မရှိရ"
  },
  {
    "id": "MM-EXO-033-019",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရားက ငါ ၏ကောင်းမွန် ခြင်းရှိသမျှ ကို သင့် ရှေ့ ၌ ငါ ရှောက် သွားစေမည်။ ထာဝရဘုရား ၏နာမ တော်ကိုလည်း၊ သင့် ရှေ့ ၌ ငါကြွေးကြော် မည်။ ငါသည် ကျေးဇူး ပြုလိုသောသူ ကို ကျေးဇူး ပြုမည်။ သနား လိုသောသူ ကိုလည်း သနား မည်။",
    "title": "ငါ၏ကောင်းမြတ်ခြင်းကို ပြမည်"
  },
  {
    "id": "MM-LEV-020-024",
    "stored_language": "my",
    "full_text": "သူ တို့ပြည် တည်းဟူသောနို့ နှင့် ပျားရည် စီး သောပြည် ကို သင် တို့သည် အမွေခံ စေခြင်းငှါ ငါ အပိုင်ပေး မည်ဟု ငါ့အမိန့် တော်ရှိပြီ။ ငါသည် သင် တို့ကို အခြားသော အမျိုး နှင့် ခွဲ ထားသော သင် တို့ဘုရား သခင်ထာဝရဘုရား ဖြစ်၏။",
    "title": "ထိုပြည်ကို အမွေခံရမည်"
  },
  {
    "id": "MM-LEV-026-009",
    "stored_language": "my",
    "full_text": "သင် တို့ကို ငါစောင့်မ သဖြင့် တိုးပွား များပြားစေ၍ ၊ သင် တို့နှင့် ငါ ပြုသော ပဋိညာဉ် ကို ငါမြဲမြံ စေမည်။",
    "title": "မျက်နှာသာပေး၍ ပွားများစေမည်"
  },
  {
    "id": "MM-LEV-026-010",
    "stored_language": "my",
    "full_text": "သိုထားသော စပါးဟောင်း ကို စား ၍ မကုန်မှီ၊ စပါးသစ် ပေါ်သောကြောင့် ၊ အဟောင်း ကို ထုတ် ရကြမည်။",
    "title": "စပါးဟောင်းကို ဆက်လက်စားရမည်"
  },
  {
    "id": "MM-LEV-026-012",
    "stored_language": "my",
    "full_text": "သင် တို့တွင် လည်း လှည့်လည် ၍ သင် တို့၏ ဘုရား သခင်ဖြစ် မည်။ သင် တို့သည်လည်း ငါ ၏ လူ ဖြစ် ကြလိမ့်မည်။",
    "title": "သင်တို့အလယ်၌ ငါကျင်လည်မည်"
  },
  {
    "id": "MM-DEU-007-006",
    "stored_language": "my",
    "full_text": "အကြောင်း မူကား၊ သင် သည် သင် ၏ ဘုရားသခင် ထာဝရဘုရား အဘို့ သန့်ရှင်း သောအမျိုး ဖြစ်၏။ မြေကြီး ပေါ် မှာ ရှိသမျှ သော လူမျိုး ထက် သင် ၏ဘုရားသခင် ထာဝရဘုရား ပိုင် ထိုက်သော အမျိုး ဖြစ် စေခြင်းငှာ သင့် ကို ရွေးချယ် တော်မူပြီ။",
    "title": "ထာဝရဘုရား၏ သန့်ရှင်းသောလူမျိုး"
  },
  {
    "id": "MM-DEU-007-013",
    "stored_language": "my",
    "full_text": "သင့် ကိုချစ် သဖြင့် ကောင်းကြီး ပေး၍ များပြား စေတော်မူမည်။ သင့် အား ပေး ခြင်းငှာ ၊ သင် ၏ဘိုးဘေး တို့ အား ကျိန်ဆို တော်မူသော ပြည် ၌ သင် ဘွားမြင် သော သား တို့ကို၎င်း ၊ သင် ၏မြေ အသီးအနှံ ၊ စပါး ၊ စပျစ်ရည် ၊ ဆီ ၊ နွား အစီး အပွား၊ သိုး စုတို့ကို၎င်းကောင်းကြီး ပေး တော်မူမည်။",
    "title": "ချစ်၍ ကောင်းချီးပေးပြီး ပွားများစေမည်"
  },
  {
    "id": "MM-DEU-007-014",
    "stored_language": "my",
    "full_text": "သင်သည် လူမျိုး တကာ တို့ထက် သာ၍ကောင်းကြီး ခံရသောသူဖြစ် ၍၊ သင် ၌ မြုံ သော ယောက်ျားမိန်းမတယောက်မျှ၊ တိရစ္ဆာန် တွင် မြုံသော အထီးအမ တကောင်မျှမ ရှိ ရ။",
    "title": "အခြားလူမျိုးများထက် ကောင်းချီးခံစားရမည်"
  },
  {
    "id": "MM-DEU-007-015",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည်လည်း ၊ အနာ ရောဂါရှိသမျှ တို့ကို သင့် ဆီ က ပယ်ရှား ၍ ၊ သင်သိ သော အဲဂုတ္တု ပြည်၏ အနာ ဆိုးကို သင် ၌ စွဲ စေတော်မ မူ။ သင့် ကိုမုန်း သောသူ အပေါင်း တို့၌ စွဲ စေတော်မူမည်။",
    "title": "ရောဂါအပေါင်းမှ ကင်းဝေးစေမည်"
  },
  {
    "id": "MM-DEU-008-009",
    "stored_language": "my",
    "full_text": "ဘာမျှ မ လို ဘဲဝစွာ စား ရသောပြည် ၊ သံ ကျောက် နှင့် ပြည့်စုံ၍၊ တောင် ထဲက ကြေးနီ ကို တူး ရသောပြည် သို့ သင့်ကို ဆောင်သွားတော်မူ၏။",
    "title": "ဘာမျှမချို့တဲ့သောပြည်"
  },
  {
    "id": "MM-DEU-015-006",
    "stored_language": "my",
    "full_text": "သင် ၏ဘုရားသခင် ထာဝရဘုရား သည်၊ ဂတိတော် ရှိသည်အတိုင်း ကောင်းကြီး ပေးတော်မူသဖြင့် ၊ သင် သည် လူမျိုး များတို့အား ချေးငှား ရသောအခွင့်ရှိ လိမ့်မည်။ သူတို့သည် သင့် အား ချေးငှား သော အခွင့်မ ရှိရ။ သင်သည် လူမျိုး များတို့ကို အစိုး ပိုင်ရလိမ့်မည်။ သူတို့ သည် သင့် ကို အစိုး မ ပိုင်ရကြ။",
    "title": "ကတိတော်အတိုင်း ကောင်းချီးပေးမည်"
  },
  {
    "id": "MM-DEU-028-003",
    "stored_language": "my",
    "full_text": "သင် သည် မြို့ ၌ မင်္ဂလာ ရှိလိမ့်မည်၊ တော ၌ မင်္ဂလာ ရှိလိမ့်မည်။",
    "title": "မြို့၌လည်း လယ်၌လည်း ကောင်းချီးခံစားရမည်"
  },
  {
    "id": "MM-DEU-028-004",
    "stored_language": "my",
    "full_text": "သားသမီး အားဖြင့်၎င်း၊ မြေ အသီး အနှံအားဖြင့်၎င်း ၊ တိရစ္ဆာန် ဘွားသော သားငယ်အားဖြင့်၎င်း ၊ သိုး နွား အစီးအပွား အားဖြင့်၎င်း မင်္ဂလာ ရှိလိမ့်မည်။",
    "title": "သင်၏သားသမီးများ ကောင်းချီးခံရမည်"
  },
  {
    "id": "MM-DEU-028-005",
    "stored_language": "my",
    "full_text": "ခြင်တောင်း ၌၎င်း၊ မုန့် နယ်သော ခွက်၌၎င်း မင်္ဂလာ ရှိလိမ့်မည်။",
    "title": "သင့်တောင်းနှင့် မုန့်နယ်ခွက် ကောင်းချီးခံရမည်"
  },
  {
    "id": "MM-DEU-028-006",
    "stored_language": "my",
    "full_text": "မိမိအိမ်ထဲသို့ ဝင် သောအခါ မင်္ဂလာ ရှိ လိမ့်မည်၊ ပြင်သို့ထွက် သောအခါ မင်္ဂလာ ရှိလိမ့်မည်။",
    "title": "ဝင်သောအခါ ထွက်သောအခါ ကောင်းချီးခံရမည်"
  },
  {
    "id": "MM-DEU-028-007",
    "stored_language": "my",
    "full_text": "သင့် တဘက် ၌ ထ သော ရန်သူ တို့ကို သင့် မျက်မှောက် ၌ ထာဝရဘုရား သည် ဒဏ် ခံစေတော်မူမည်။ သူတို့သည် တ လမ်းတည်းဖြင့် သင် ရှိရာသို့ လာ သော်လည်း ၊ လမ်း ခုနှစ် သွယ်ဖြင့် သင့် ရှေ့ မှ ပြေး ကြလိမ့်မည်။",
    "title": "ရန်သူတို့ကို အောင်နိုင်မည်"
  },
  {
    "id": "MM-DEU-028-008",
    "stored_language": "my",
    "full_text": "သင် ၏ ဘဏ္ဍာ တိုက်၌ ၎င်း၊ သင် ပြု လေရာရာ ၌ ၎င်း ၊ ထာဝရဘုရား သည် သင့် အပေါ် မှာ မင်္ဂလာ ရောက် စေခြင်းငှာမိန့် တော်မူမည်။ သင် ၏ ဘုရားသခင် ထာဝရဘုရား ပေး တော်မူသော ပြည် ၌ သင့် ကို ကောင်းကြီး မင်္ဂလာပေးတော်မူမည်။",
    "title": "သင့်ကျီများနှင့် လုပ်ဆောင်မှုများ ကောင်းချီးခံရမည်"
  },
  {
    "id": "MM-DEU-028-010",
    "stored_language": "my",
    "full_text": "သင် သည် ထာဝရဘုရား ၏ နာမတော် ဖြင့် ခေါ်ဝေါ် သမုတ်ခြင်းကိုခံရသည်ဟု လူမျိုး ခပ်သိမ်း တို့ သည် သိမြင် ၍ သင့် ကို ကြောက်ရွံ့ ကြလိမ့်မည်။",
    "title": "သင်သည် ထာဝရဘုရား၏လူဖြစ်ကြောင်း သိမြင်ကြမည်"
  },
  {
    "id": "MM-DEU-028-011",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် သင့် အား ပေး ခြင်းငှာ ဘိုးဘေး တို့အား ကျိန်ဆို တော်မူသော ပြည် ၌ ဥစ္စာ ပစ္စည်း၊ သားသမီး ၊ တိရစ္ဆာန် အတိုးအပွား၊ မြေ အသီးအနှံ များကို ကြွယ်ဝ စေတော်မူမည်။",
    "title": "များစွာ ကြွယ်ဝစေမည်"
  },
  {
    "id": "MM-DEU-031-006",
    "stored_language": "my",
    "full_text": "အားယူ ၍ ရဲရင့် ခြင်းရှိကြလော့။ မ စိုးရိမ် ကြနှင့်။ သူ တို့ကို မ ကြောက် ကြနှင့်။ ထာဝရဘုရား သည် သင် တို့ဘုရားသခင် ဖြစ်၍သင် တို့နှင့်အတူ ကိုယ်တိုင်ကြွ တော်မူမည်။ သင် တို့ကို စွန့် တော်မ မူ၊ ပစ် ထားတော်မ မူဟု ဟောပြော ၏။",
    "title": "အားယူ၍ ရဲရင့်လော့"
  },
  {
    "id": "MM-DEU-031-008",
    "stored_language": "my",
    "full_text": "သင့် ရှေ့ မှာ ထာဝရဘုရား သည် ကိုယ်တိုင်ကြွ ၍ သင် နှင့် ရှိ တော်မူလိမ့်မည်။ သင့် ကိုစွန့် တော်မ မူ၊ ပစ် ထား တော်မ မူ။ မ စိုးရိမ် နှင့်၊ စိတ် မ ပျက်နှင့်ဟု ဣသရေလ အမျိုးသားအပေါင်း တို့ရှေ့ မှာ ပြော ဆို၏။",
    "title": "ထာဝရဘုရားသည် သင့်ရှေ့၌ ကြွသွားမည်"
  },
  {
    "id": "MM-DEU-033-027",
    "stored_language": "my",
    "full_text": "ရှေ့ဦးစွာ သောဘုရားသခင် သည် သင့်ခိုလှုံ ရာ ဖြစ်၍ ၊ နိစ္စ ထာဝရ လက်ရုံး တော်ဖြင့် သင့် ကို ထောက်မ တော်မူ၏။ ရန်သူ တို့ကို သင့် ရှေ့ မှ နှင်ထုတ် ၍ သူတို့ကို ဖျက်ဆီး သောအခွင့် ပေးတော်မူမည်။",
    "title": "ထာဝရဘုရားသည် သင်၏ခိုလှုံရာ"
  },
  {
    "id": "MM-JOS-001-005",
    "stored_language": "my",
    "full_text": "သင့် အသက် တည်သည် ကာလ ပတ်လုံး သင့် ရှေ့ မှာ အဘယ်သူမျှမ ခံ မရပ်နိုင်ရာ။ မောရှေ နှင့်အတူ ငါရှိ သကဲ့သို့ သင် နှင့်အတူ ငါရှိ လိမ့်မည်။ ငါသည် သင့် ကို မ စွန့် ၊ သင့် ကိုပစ် ၍မ ထား။",
    "title": "သင့်ကို မည်သူမျှ မဆီးတားနိုင်"
  },
  {
    "id": "MM-JOS-001-009",
    "stored_language": "my",
    "full_text": "သင့် ကို ငါမှာ ထားသည်မ ဟုတ်လော။ အား ယူ၍ ရဲရင့် ခြင်းရှိလော့။ မ ကြောက် နှင့်၊ စိတ် မ ပျက်နှင့်။ သွား လေရာရာ၌ သင် ၏ဘုရား သခင်ထာဝရဘုရား ရှိသည်ဟု မိန့်တော်မူ၏။",
    "title": "အားယူ၍ ရဲရင့်လော့"
  },
  {
    "id": "MM-JOS-023-005",
    "stored_language": "my",
    "full_text": "သင် တို့၏ ဘုရား သခင်ထာဝရဘုရား ဂတိ တော် ရှိသည်အတိုင်း ၊ ဤလူမျိုးတို့ကို နှင်ထုတ် ၍ သင် တို့မမြင်ရအောင် သုတ်သင် ပယ်ရှင်းတော်မူသဖြင့်၊ သူ တို့၏ မြေ ကို သင်တို့သည် အပိုင် ရကြလိမ့်မည်။",
    "title": "ထာဝရဘုရားသည် ရန်သူတို့ကို နှင်ထုတ်မည်"
  },
  {
    "id": "MM-1CH-016-034",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် ကောင်းမြတ် တော်မူ၍၊ ကရုဏာ တော်အစဉ်အမြဲ တည် သောကြောင့် ၊ ဂုဏ် ကျေးဇူးတော်ကို ချီးမွမ်းကြလော့။",
    "title": "ထာဝရဘုရား၏ ကရုဏာတော် အစဉ်အမြဲတည်၏"
  },
  {
    "id": "MM-1CH-017-008",
    "stored_language": "my",
    "full_text": "သင်သွား လေရာရာ ၌ ငါလိုက် ၍ ၊ သင် ၏ရန်သူ အပေါင်း တို့ကို သင့် ရှေ့ မှာ ပယ်ရှား သဖြင့် ၊ မြေကြီး သား လူကြီး ဂုဏ် အသရေကဲ့သို့ သင် ၌ ဂုဏ် အသရေကို ငါပေး ပြီ။",
    "title": "သွားလေရာ ငါသည် သင်နှင့်အတူရှိခဲ့၏"
  },
  {
    "id": "MM-JOB-008-007",
    "stored_language": "my",
    "full_text": "သင် သည်အစ ဦး၌ ငယ် သော်လည်း၊ နောက်ဆုံး ၌ အလွန် ကြီးပွါး လိမ့်မည်။",
    "title": "နောက်ဆုံး၌ အလွန်ကြီးပွားမည်"
  },
  {
    "id": "MM-JOB-011-016",
    "stored_language": "my",
    "full_text": "ခံပြီးသောဒုက္ခ ဆင်းရဲကို မေ့လျော့ လိမ့်မည်။ လွန် သွားပြီးသော ရေ ကိုကဲ့သို့ အောက်မေ့ လိမ့်မည်။",
    "title": "ဒုက္ခကို မေ့လျော့ရမည်"
  },
  {
    "id": "MM-JOB-011-017",
    "stored_language": "my",
    "full_text": "သင်၏အသက် သည်မွန်းတည့် အရောင်ထက် ထွန်းလင်း လိမ့်မည်။ ယခုမှောင်မိုက် သော်လည်းနံနက် ကဲ့သို့ လင်းလိမ့်မည်။",
    "title": "အသက်တာသည် မွန်းတည့်ချိန်ထက် တောက်ပမည်"
  },
  {
    "id": "MM-JOB-011-018",
    "stored_language": "my",
    "full_text": "မြော်လင့် စရာရှိ သောကြောင့် မ စိုးရိမ်ဘဲနေလိမ့်မည်။ ယခုအရှုံးခံရသော်လည်းလုံခြုံ စွာ ငြိမ်ဝပ် လိမ့်မည်။",
    "title": "မျှော်လင့်ခြင်းရှိ၍ လုံခြုံမည်"
  },
  {
    "id": "MM-JOB-011-019",
    "stored_language": "my",
    "full_text": "အိပ် သောအခါ အဘယ် သူမျှမချောက် မလှန့်ရ။ လူများ တို့သည် သင့် ကိုတောင်းပန် ကြလိမ့်မည်။",
    "title": "ကြောက်ရွံ့ခြင်းမရှိဘဲ အိပ်စက်ရမည်"
  },
  {
    "id": "MM-PSA-002-008",
    "stored_language": "my",
    "full_text": "ငါ့ ကိုတောင်း လော့။ လူ အမျိုးမျိုးတို့ကို သင် ၏ အမွေ ဥစ္စာဘို့ ငါပေး မည်။ မြေကြီး စွန်း တိုင်အောင်ပိုင် ထိုက်သော အခွင့်ကိုလည်း ငါပေးမည်။",
    "title": "လူမျိုးတို့ကို အမွေပေးမည်"
  },
  {
    "id": "MM-PSA-020-004",
    "stored_language": "my",
    "full_text": "ကိုယ်တော် ၏ စိတ် အလိုရှိသည်အတိုင်း ပေး သနား၍ ၊ အကြံ အစည်တော်ရှိသမျှ တို့ကို ပြည့်စုံ စေခြင်းငှါ ပြုတော်မူပါစေသော။",
    "title": "စိတ်နှလုံးအလိုဆန္ဒ ပြည့်စုံပါစေ"
  },
  {
    "id": "MM-PSA-027-014",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား ကို မြော်လင့် လော့။ အား ယူ၍ ရဲရင့် သော စိတ် နှလုံးရှိလော့။ ထာဝရဘုရား ကို မြော်လင့် လျက်နေလော့။",
    "title": "ထာဝရဘုရားကို မျှော်လင့်လော့"
  },
  {
    "id": "MM-PSA-029-011",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် မိမိ လူစု ကို ခိုင်ခံ့ စေတော်မူမည်။ ထာဝရဘုရား သည် မိမိ လူစု အား ငြိမ်သက် ခြင်း ကောင်းကြီး မင်္ဂလာကို ပေးတော်မူမည်။",
    "title": "ထာဝရဘုရားသည် မိမိလူတို့ကို ခွန်အားပေး၏"
  },
  {
    "id": "MM-PSA-032-008A",
    "stored_language": "my",
    "full_text": "သင့် ကိုငါသွန်သင် မည်။ သင် သွား ရမည့်လမ်း ကို ပြ ညွှန်မည်။ သင့် ကိုကြည့်ရှု ပြုစုမည်။",
    "title": "သွားရမည့်လမ်းကို သွန်သင်မည်"
  },
  {
    "id": "MM-PSA-034-005",
    "stored_language": "my",
    "full_text": "ထာဝရ ဘုရားကို မျှော်ကြည့် ကြလော့။ အလင်း ကို ရကြလိမ့်မည်။ မျက်နှာ ရှက်ကြောက် ခြင်းနှင့် ကင်းလွတ် ကြလိမ့်မည်။",
    "title": "ထာဝရဘုရားကို မျှော်ကြည့်၍ အလင်းရမည်"
  },
  {
    "id": "MM-PSA-034-007",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား ကို ကြောက်ရွံ့ သောသူတို့ ပတ်လည် ၌ ကောင်းကင် တမန်တော်တို့သည် တပ်ချ ၍ ကယ် လွှတ် တတ်ကြ၏။",
    "title": "ထာဝရဘုရား၏ ကောင်းကင်တမန် စောင့်ရှောက်၏"
  },
  {
    "id": "MM-PSA-034-010",
    "stored_language": "my",
    "full_text": "ခြင်္သေ့ တို့သည် ဆင်းရဲ ၍ ငတ်မွတ် ခြင်းကို ခံရသော်လည်း ၊ ထာဝရဘုရား ကို ရှာ သောသူတို့၌ ကောင်း သောအရာတစုံ တခုမျှ မ လို ရာ။",
    "title": "ထာဝရဘုရားကို ရှာသောသူသည် ကောင်းသောအရာ မချို့တဲ့ရ"
  },
  {
    "id": "MM-PSA-037-003",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား ကို ခိုလှုံ ၍ ၊ ကောင်း သောအကျင့် ကို ကျင့် လော့။ ပြည် တော်၌နေ ၍ ၊ သစ္စာ တရားကို ကျက်စား လော့။",
    "title": "ထာဝရဘုရားကို ခိုလှုံ၍ ကောင်းသောအကျင့်ကို ကျင့်လော့"
  },
  {
    "id": "MM-PSA-037-004",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား ၌ မွေ့လျော် ခြင်းရှိလော့။ သို့ပြုလျှင် ၊ စိတ် နှလုံးအလို ပြည့်စုံရသောအခွင့်ကိုပေး တော်မူ မည်။",
    "title": "ထာဝရဘုရား၌ မွေ့လျော်လော့"
  },
  {
    "id": "MM-PSA-037-005",
    "stored_language": "my",
    "full_text": "ကိုယ် အမှု အရာကို ထာဝရဘုရား ၌ အပ် လော့။ ကိုယ်တော် ကို ကိုးစား လော့။ သို့ပြုလျှင် စီရင် တော်မူ မည်။",
    "title": "သင့်လမ်းကို ထာဝရဘုရားထံ အပ်နှံလော့"
  },
  {
    "id": "MM-PSA-037-006",
    "stored_language": "my",
    "full_text": "သင် ၏ဖြောင့်မတ် ခြင်းအကြောင်းကို အလင်း ကဲ့ သို့၎င်း ၊ တရား သဖြင့်ပြုခြင်းအရာကို မွန်းတည့် ရောင်ခြည် ကဲ့ သို့၎င်း ဘော်ပြ တော်မူမည်။",
    "title": "သင်၏ဖြောင့်မတ်ခြင်းကို အရုဏ်ကဲ့သို့ တောက်ပစေမည်"
  },
  {
    "id": "MM-PSA-037-018",
    "stored_language": "my",
    "full_text": "ဖြောင့်မတ် သောသူတို့၏ နေ့ရက် ကာလကို ထာဝရဘုရား သိ မှတ်တော်မူ၍ ၊ သူ တို့၏ အမွေ ဥစ္စာသည်အစဉ် အမြဲတည် လိမ့်မည်။",
    "title": "ဖြောင့်မတ်သူတို့ကို ထာဝရဘုရား စောင့်ရှောက်၏"
  },
  {
    "id": "MM-PSA-037-026",
    "stored_language": "my",
    "full_text": "သူသည်အစဉ် သနား သောစိတ် ရှိသည်နှင့် ၊ သူတပါးတို့အား ချေးငှါး တတ်သည်ဖြစ်၍ ၊ သူ ၏သား မြေး တို့သည် ကောင်းကြီး မင်္ဂလာကိုခံရကြ၏။",
    "title": "သားမြေးတို့သည် ကောင်းချီးမင်္ဂလာခံရမည်"
  },
  {
    "id": "MM-PSA-037-034",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား ကို မြော်လင့် ၍ ၊ လမ်း တော်ကို ရှောက်သွား လော့။ ပြည် တော်ကို အမွေ ခံရသောအခွင့်နှင့် ချီးမြှောက် တော်မူမည်။ မတရား သောသူတို့ ဆုံးရှုံး ခြင်းကို သင်သည် ကြည့်မြင် ရလိမ့်မည်။",
    "title": "ထာဝရဘုရားကို မျှော်လင့်၍ လမ်းတော်ကို လိုက်လော့"
  },
  {
    "id": "MM-PSA-055-022",
    "stored_language": "my",
    "full_text": "ထမ်းရွက်ရသောဝန် ကို ထာဝရဘုရား ၌ ချ ထား လော့။ သင့် ကို မစ တော်မူမည်။ ဖြောင့်မတ် သောသူကို အစဉ် အမြဲလှုပ်ရှား စေ တော်မ မူရာ။",
    "title": "သင်၏ဝန်ကို ထာဝရဘုရားထံ အပ်လော့"
  },
  {
    "id": "MM-PSA-081-010",
    "stored_language": "my",
    "full_text": "ငါ သည်သင့် ကို အဲဂုတ္တု ပြည် မှ ကယ်နှုတ်ဆောင် ယူခဲ့ပြီးသောသင် ၏ဘုရား သခင်ထာဝရဘုရား ဖြစ်၏။ သင် ၏နှုတ် ကို ကျယ်ကျယ်ဖွင့် လော့။ ဝပြော စွာ ကျွေး မည်။",
    "title": "ငါသည် သင်၏ဘုရားသခင် ထာဝရဘုရားဖြစ်၏"
  },
  {
    "id": "MM-PSA-081-016",
    "stored_language": "my",
    "full_text": "အကောင်း ဆုံးသော ဆန် စပါးနှင့် ငါကျွေး မည်။ ကျောက် ထဲ က ထွက်သောပျားရည် နှင့် လည်း ဝပြော စေမည်။",
    "title": "အကောင်းဆုံးဂျုံနှင့် ကျွေးမွေးမည်"
  },
  {
    "id": "MM-PSA-089-021",
    "stored_language": "my",
    "full_text": "သူ့ ဘက် မှာ ငါ့ လက် သည် တည် လိမ့်မည်။ ငါ့ လက်ရုံး သည် သူ့ ကို မြဲမြံ ခိုင်ခံ့စေမည်။",
    "title": "ငါ၏လက်သည် သူ့ကို ထောက်မမည်"
  },
  {
    "id": "MM-PSA-089-022",
    "stored_language": "my",
    "full_text": "ရန်သူ သည် သူ ၏ ဥစ္စာကို အနိုင်အထက်မ ယူ ရ။ မ တရားသောသူ သည် မ ညှဉ်းဆဲ ရ။",
    "title": "ရန်သူသည် သူ့ကို မနိုင်ရ"
  },
  {
    "id": "MM-PSA-089-023",
    "stored_language": "my",
    "full_text": "သူ ၏ ရန်သူ တို့ကို သူ့ ရှေ့ မှာ ငါနှိပ်စက် ၍ ၊ သူ့ ကိုမုန်း သောသူတို့ ကို ဒဏ်ခတ် မည်။",
    "title": "သူ၏ရန်သူတို့ကို ချေမှုန်းမည်"
  },
  {
    "id": "MM-PSA-089-024",
    "stored_language": "my",
    "full_text": "ငါ ၏သစ္စာ နှင့် ကရုဏာ သည် သူ့ ဘက် မှာနေ၍ ၊ ငါ ၏နာမ အားဖြင့် သူ ၏ ဦးချို သည် ချီးမြှောက် လျက် ရှိလိမ့်မည်။",
    "title": "ငါ၏သစ္စာရှိသောမေတ္တာသည် သူနှင့်အတူရှိမည်"
  },
  {
    "id": "MM-PSA-089-028",
    "stored_language": "my",
    "full_text": "ငါ ၏ ကရုဏာ ကို သူ့ အဘို့ ငါသည် အစဉ် စောင့် ၍ ၊ ငါ ၏ ပဋိညာဉ် တရားသည် သူ ၌ မြဲမြံ လိမ့်မည်။",
    "title": "ငါ၏မေတ္တာ ထာဝရတည်မည်"
  },
  {
    "id": "MM-PSA-091-004",
    "stored_language": "my",
    "full_text": "အတောင် တော် အမွေး နှင့် ဖုံးအုပ် တော်မူ၍ ၊ အတောင် တော်အောက် ၌ သင် သည်လုံခြုံ စွာ နေရလိမ့်မည်။ သစ္စာ တော်သည် သင်၏ ဒိုင်း လွှားဖြစ်လိမ့်မည်။",
    "title": "အတောင်တော်အောက်၌ ခိုလှုံရာ"
  },
  {
    "id": "MM-PSA-091-011",
    "stored_language": "my",
    "full_text": "သွား လေရာရာ၌ သင့် ကိုစောင့်ရှောက် စေခြင်းငှါ ၊ ကောင်းကင် တမန်တို့အား သင့် အဘို့ မှာ ထား တော်မူ သည်ဖြစ်၍၊",
    "title": "ကောင်းကင်တမန်တို့ စောင့်ရှောက်မည်"
  },
  {
    "id": "MM-PSA-091-016",
    "stored_language": "my",
    "full_text": "ရှည် သောအသက်နှင့် သူ့ ကိုရောင့်ရဲ စေ၍ ၊ ငါ ၏ ကယ်တင် ခြင်းကျေးဇူးကို သူ့ အား ပြ မည်။",
    "title": "အသက်ရှည်ခြင်းနှင့် ပြည့်ဝစေမည်"
  },
  {
    "id": "MM-PSA-103-005",
    "stored_language": "my",
    "full_text": "သင့်ကို အသက်ကြီးစဉ်၊ ကောင်း သောအရာနှင့် ရောင့်ရဲ စေတော်မူသဖြင့်၊ သင် ၏အရွယ် သည် ရွှေလင်းတ ၏အရွယ်ကဲ့သို့ ပြုပြင် ခြင်းရှိ၏။",
    "title": "ကောင်းသောအရာများဖြင့် ပြည့်ဝစေ၏"
  },
  {
    "id": "MM-PSA-103-013",
    "stored_language": "my",
    "full_text": "အဘ သည်သား တို့ကို သနား စုံမက်သည်နည်းတူ ၊ ထာဝရဘုရား သည် ကြောက်ရွံ့ သောသူတို့ကို သနား စုံမက်တော်မူ၏။",
    "title": "ဖခင်ကဲ့သို့ သနားတော်မူ၏"
  },
  {
    "id": "MM-PSA-115-014",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် သင် တို့နှင့် သင် တို့သား မြေးတို့၌ မင်္ဂလာကို တိုးပွား စေတော်မူမည်။",
    "title": "သင်နှင့် သားသမီးတို့ ပွားများပါစေ"
  },
  {
    "id": "MM-PSA-115-015",
    "stored_language": "my",
    "full_text": "သင် တို့သည် ကောင်းကင် နှင့် မြေကြီး ကို ဖန်ဆင်း သော ထာဝရဘုရား ကောင်းကြီး ပေးတော်မူသောသူ ဖြစ်ကြ၏။",
    "title": "ဖန်ဆင်းရှင်ထံမှ ကောင်းချီး"
  },
  {
    "id": "MM-PSA-121-003",
    "stored_language": "my",
    "full_text": "သင် ၏ ခြေ ကို ချော် စေခြင်းငှါ အခွင့်ပေး တော် မ မူ။ သင့် ကို စောင့် သောသူသည် အိပ် တော်မ မူ။",
    "title": "သင့်ခြေကို ချော်စေမည်မဟုတ်"
  },
  {
    "id": "MM-PSA-121-005",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် သင့် ကို စောင့် တော်မူ၏။ ထာဝရဘုရား သည် သင် ၏လက်ျာ ဘက်၌ ရှိသောသင် ခိုလှုံရာ အရိပ် ဖြစ်တော်မူ၏။",
    "title": "ထာဝရဘုရားသည် သင့်ကို စောင့်ရှောက်၏"
  },
  {
    "id": "MM-PSA-121-006",
    "stored_language": "my",
    "full_text": "နေ့ အချိန်၌ နေ အားဖြင့်၎င်း၊ ညဉ့် အချိန်၌ လ အားဖြင့် ၎င်း အထိ အခိုက်မ ရှိရာ။",
    "title": "နေ့ည ဘေးမသင့်ရ"
  },
  {
    "id": "MM-PSA-121-007",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် မ ကောင်းသောအမှုအရာ အလုံးစုံ တို့ကို ကွယ်ကာ ၍၊ သင် ၏အသက် ကို စောင့် တော်မူလိမ့်မည်။",
    "title": "ဘေးအပေါင်းမှ ကာကွယ်မည်"
  },
  {
    "id": "MM-PSA-121-008",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် သင် ၏ ထွက် ခြင်းနှင့် ဝင် ခြင်းတို့ကို ယခု မှစ၍ အစဉ် အပြတ် စောင့် တော်မူလိမ့်မည်။",
    "title": "ဝင်ထွက်သမျှ စောင့်ရှောက်မည်"
  },
  {
    "id": "MM-PSA-126-003",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် ငါ တို့အဘို့ ကြီး သောအမှုကို ပြုတော်မူပြီ။ ငါတို့သည်လည်း ဝမ်းမြောက် လျက် နေ ကြ ၏။",
    "title": "ထာဝရဘုရားသည် ငါတို့အဖို့ ကြီးမြတ်သောအမှု ပြုတော်မူပြီ"
  },
  {
    "id": "MM-PSA-128-002",
    "stored_language": "my",
    "full_text": "ထိုသို့ပြုလျှင် သင် သည် မိမိလက် နှင့် လုပ်ဆောင် ၍ရသောအစာကို စား ရလိမ့်မည်။ မင်္ဂလာ ရှိ၍ ကောင်းစား ရလိမ့်မည်။",
    "title": "လုပ်အား၏အသီးကို စားရမည်"
  },
  {
    "id": "MM-PSA-128-005",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် ဇိအုန် တောင်ပေါ်က ကောင်းကြီး ပေးတော်မူ၍ ၊ ယေရုရှလင် မြို့ခံရသောကောင်းကျိုး ကို တသက်လုံး မြင် ရလိမ့်မည်။",
    "title": "ဇိအုန်တောင်မှ ကောင်းချီးပေးပါစေ"
  },
  {
    "id": "MM-PSA-145-009",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် ခပ်သိမ်း သောသူတို့အား ကျေးဇူး ပြုချင်သော သဘောရှိ၍ ၊ ဖန်ဆင်း တော်မူသမျှ တို့ကို သနား စုံမက်တော်မူ၏။",
    "title": "ထာဝရဘုရားသည် လူအပေါင်းတို့အား ကောင်းမြတ်တော်မူ၏"
  },
  {
    "id": "MM-PRO-003-023-024",
    "stored_language": "my",
    "full_text": "သင် သည်ခရီး သွားရာ၌ ဘေး မရှိ။ ခြေ မ တိုက်မိ ဘဲ သွား လိမ့်မည်။ အိပ် သောအခါ ကြောက် စရာမ ရှိရ။ ကောင်းမွန် စွာ အိပ်ပျော် ရလိမ့်မည်။",
    "title": "လုံခြုံစွာ လျှောက်လှမ်းရမည်"
  },
  {
    "id": "MM-PRO-003-026",
    "stored_language": "my",
    "full_text": "အကြောင်း မူကား၊ ထာဝရဘုရား သည် သင် ယုံကြည် ကိုးစားရာ ဖြစ် ၍ ၊ သင် ၏ခြေ ကိုမ ကျော့မိစေခြင်းငှါစောင့်မ တော်မူလိမ့်မည်။",
    "title": "ထာဝရဘုရားသည် သင့်ဘက်၌ ရှိမည်"
  },
  {
    "id": "MM-PRO-008-017",
    "stored_language": "my",
    "full_text": "ငါ့ ကိုချစ် သောသူတို့ ကို ငါချစ် ၏။ ငါ့ ကိုကြိုးစား၍ ရှာ သောသူတို့သည် တွေ့ တတ်ကြ၏။",
    "title": "ငါ့ကို ချစ်သောသူတို့ကို ငါချစ်၏"
  },
  {
    "id": "MM-PRO-008-019",
    "stored_language": "my",
    "full_text": "ငါ ပေးသောအကျိုး သည် ရွှေ ထက်မက ၊ ရွှေစင် ထက် သာ၍မြတ်၏။ ငါ ကြောင့်ရသောအခွန် ဘဏ္ဍာသည် ငွေ တော်ထက် သာ၍မြတ် ၏။",
    "title": "ငါ၏အသီးသည် ရွှေစင်ထက် သာ၍ကောင်း၏"
  },
  {
    "id": "MM-PRO-008-021",
    "stored_language": "my",
    "full_text": "ငါ့ ကိုချစ် သောသူတို့ သည် အမွေ ခံရသောအခွင့်နှင့် ၊ သူ တို့ဘဏ္ဍာ တိုက်ပြည့်ဝ စေသော အခွင့်ကို ငါပေးတတ်၏။",
    "title": "ကြွယ်ဝသောအမွေကို ပေးမည်"
  },
  {
    "id": "MM-PRO-009-011",
    "stored_language": "my",
    "full_text": "အကြောင်း မူကား၊ ငါ့ ကိုအမှီပြု ၍၊ သင် ၏ နေ့ရက် ကာလနှင့် အသက် အပိုင်းအခြား နှစ် ပေါင်း ကာလ တိုးပွါး လိမ့်မည်။",
    "title": "ပညာအားဖြင့် အသက်ရှည်မည်"
  },
  {
    "id": "MM-ISA-030-021",
    "stored_language": "my",
    "full_text": "သင်သည် လက်ျာ ဘက်၊ လက်ဝဲ ဘက်သို့လမ်းလွဲလျှင်၊ ဤမည်သောလမ်းသည် မှန်၏။ ဤ လမ်း ၌သွား လော့ဟု သင့် နောက် ၌ ပြောသောစကား သံကို ကိုယ် နား နှင့် ကြား ရလိမ့်မည်။",
    "title": "ဤလမ်းသည် သင်သွားရမည့်လမ်းဖြစ်၏"
  },
  {
    "id": "MM-ISA-040-031",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား ကို မြော်လင့် သောသူတို့မူကား ၊ အား ပြည့် ကြလိမ့်မည်။ ရွှေလင်းတ ကဲ့သို့ မိမိတို့ အတောင် ကို အသစ်ပြုပြင် ကြလိမ့်မည်။ ပြေး သော်လည်း မ ပင်ပန်း ၊ ခရီးသွား သောအခါ မ မော ရကြ။",
    "title": "ခွန်အားအသစ် ရရှိမည်"
  },
  {
    "id": "MM-ISA-041-010",
    "stored_language": "my",
    "full_text": "မ စိုးရိမ် နှင့်။ ငါ သည် သင့် ဘက် မှာ ရှိ၏။ မကြောက်နှင့်။ သင် ၏ဘုရား သခင်ငါ သည် သင့် ကို ခိုင်ခံ့ စေမည်။ သင့် ကို စောင့်မ မည်။ ငါ့ သစ္စာ လက်ျာ လက်ဖြင့် ထောက် ပင့်မည်။",
    "title": "မကြောက်နှင့်၊ ငါသည် သင်နှင့်အတူရှိ၏"
  },
  {
    "id": "MM-ISA-041-011",
    "stored_language": "my",
    "full_text": "သင် ၌ အမျက် ထွက်သောသူတို့ သည် ရှက်ကြောက် ခြင်းနှင့် မျက်နှာပျက် ခြင်း ရှိကြလိမ့်မည်။ သင် ၌ ရန်ပြု သောသူ တို့ သည် အဘယ်မျှ မဟုတ်သကဲ့သို့ ဖြစ် ၍၊ ရှင်းရှင်းပျက်စီး ခြင်းသို့ ရောက်ကြလိမ့်မည်။",
    "title": "ရန်သူတို့ အရှက်ကွဲမည်"
  },
  {
    "id": "MM-ISA-041-012",
    "stored_language": "my",
    "full_text": "သင် နှင့် ဆန့်ကျင် ဘက်ပြုသောသူ တို့ ကို သင် သည် ရှာ ၍ မ တွေ့ ရ။ သင့် ကို စစ်တိုက် သောသူ တို့ သည် အဘယ် မျှ မဟုတ်သကဲ့သို့ ၎င်း၊ အနတ္တ သက်သက်ကဲ့သို့ ၎င်း ဖြစ် ကြလိမ့်မည်။",
    "title": "ရန်သူတို့ကို ရှာသော်လည်း မတွေ့ရ"
  },
  {
    "id": "MM-ISA-041-013",
    "stored_language": "my",
    "full_text": "အကြောင်း မူကား၊ သင် ၏ဘုရား သခင်ထာဝရဘုရား က၊ မ စိုးရိမ် နှင့်။ ငါ မစ မည်ဟု သင့် အား ဆို လျက်၊ သင် ၏လက်ျာ လက်ကို ကိုင် မည်။",
    "title": "သင်၏လက်ကို ကိုင်ထားတော်မူ၏"
  },
  {
    "id": "MM-ISA-041-015",
    "stored_language": "my",
    "full_text": "ငါ သည် သင့်ကို အသွား ရှိ သောစပါးနယ်စရာ ယန္တရား စက် အသစ် ဖြစ် စေမည်။ သင်သည် တောင် ကြီး တို့ကို နယ်၍ ညက် စေမည်။ တောင် ငယ်တို့ကို ဖွဲ ကဲ့သို့ ဖြစ် စေမည်။",
    "title": "တောင်ကြီးတို့ကို နယ်၍ ညက်စေမည်"
  },
  {
    "id": "MM-ISA-042-006-007",
    "stored_language": "my",
    "full_text": "ငါ ထာဝရဘုရား သည် သင့် ကို တရား သဖြင့် ခေါ် ထားသည်ဖြစ်၍၊ လက် ဆွဲ လျက် ထောက်မ မည်။ သင်သည် ကန်း သောမျက်စိ တို့ကိုဖွင့် စိမ့်သောငှါ ၎င်း၊ ချုပ် ထားသောသူတို့ကို လွှတ် စိမ့်သောငှါ ၎င်း၊ မှောင်မိုက် ၌နေ သောသူတို့ကို အမိုက်ထောင် ထဲက နှုတ်ယူစိမ့်သောငှါ၎င်း၊ သင့်ကို လူ များနှင့်ပဋိညာဉ်ဖွဲ့စရာ ဘို့ ၊ လူ အမျိုးမျိုးလင်းစရာ ဘို့ ခန့် ထားမည်။",
    "title": "ဖြောင့်မတ်ခြင်း၌ သင့်ကို ခေါ်တော်မူပြီ"
  },
  {
    "id": "MM-ISA-043-002",
    "stored_language": "my",
    "full_text": "သင့် ကို ဖန်ဆင်း တော်မူသောဘုရား၊ ဘွားစ ကပင် သင့် ကို ပြုပြင် ၍၊ နောင်၌လည်း မစ လတံ့သော ထာဝရဘုရား မိန့် တော်မူသည်ကား ၊ ငါ့ ကျွန် ယာကုပ် ၊ ငါရွေးကောက် သောသူ ယေရှုရုန် ၊ မ စိုးရိမ် နှင့်။",
    "title": "ရေကိုဖြတ်သန်းသောအခါ ငါသည် သင်နှင့်အတူရှိမည်"
  },
  {
    "id": "MM-ISA-043-019",
    "stored_language": "my",
    "full_text": "ငါသည် တပိုင်း နှင့် မီး မွေးပြီး။ မုန့် ကိုလည်း ထိုမီးခဲ ပေါ် မှာ ဖုတ် လေပြီ။ အမဲသား ကိုလည်း ကင် ၍ စား လေပြီ။ ကြွင်း သော အပိုင်းကို စက်ဆုပ် ရွံ့ရှာဘွယ် ဖြစ် စေရမည်လော။ သစ်သား ရှေ့ မှာ ငါပြပ်ဝပ် ရမည် လောဟု စိတ် နှလုံးထဲမှာ အောက်မေ့ ဆင်ခြင်နိုင်သော ဉာဏ် ပညာ အလျှင်းမ ရှိပါတကား။",
    "title": "အသစ်သောအမှုကို ငါပြုမည်"
  },
  {
    "id": "MM-ISA-044-003B",
    "stored_language": "my",
    "full_text": "သင် ၏ အမျိုး အပေါ် မှာ ငါ့ ဝိညာဉ် ကို၎င်း၊ သင် ၏အနွှယ် အပေါ် မှာ ငါ့ ကောင်းကြီး မင်္ဂလာကို ၎င်း ငါသွန်းလောင်း မည်။",
    "title": "သင့်အမျိုးအနွယ်အပေါ် ဝိညာဉ်တော်နှင့် ကောင်းချီးသွန်းလောင်းမည်"
  },
  {
    "id": "MM-ISA-045-002",
    "stored_language": "my",
    "full_text": "သင့် ရှေ့ မှာ ငါ သွား ၍ မြင့် သောအရပ်ကို ညီ စေမည်။ ကြေးဝါ တံခါး တို့ကို ချိုး ၍ ၊ သံ ကန့်လန့် တို့ကို အပိုင်းပိုင်းဖြတ် မည်။",
    "title": "ငါသည် သင့်ရှေ့၌ ကြွ၍ လမ်းကို ဖြောင့်စေမည်"
  },
  {
    "id": "MM-ISA-049-015",
    "stored_language": "my",
    "full_text": "မိန်းမ သည် မိမိဘွား သော သား ကို မသနား သည်တိုင်အောင်၊ မိမိ နို့စို့ သူငယ်ကို မေ့လျော့ နိုင်သလော။ အကယ်၍မေ့လျော့ သော်လည်း ၊ သင့် ကို ငါ မ မေ့လျော့။",
    "title": "သင့်ကို ငါမမေ့နိုင်"
  },
  {
    "id": "MM-ISA-049-016",
    "stored_language": "my",
    "full_text": "ငါသည် ကိုယ်လက်ဝါး ၌ သင့် ကို စာထိုး ပြီ။ သင် ၏ မြို့ရိုး သည် ငါ့ ရှေ့ မှာ အစဉ် ရှိ၏။",
    "title": "ငါ၏လက်ဖဝါးပေါ်၌ သင့်ကို ရေးထိုးထား၏"
  },
  {
    "id": "MM-ISA-054-002",
    "stored_language": "my",
    "full_text": "သင် ၏တဲ ရာ ကို ကျယ် စေလော့။ သင် ၏နေရာ မျက်နှာကြက် ကို ကြက် ဦးလော့။ နှမြော သောစိတ် မ ရှိ နှင့်။ ကြိုး တို့ကို ရှည် စေဦးလော့။ တိုင် တို့ကို မြဲစွာ စိုက် လော့။",
    "title": "သင့်တဲနေရာကို ကျယ်စေလော့"
  },
  {
    "id": "MM-ISA-054-003",
    "stored_language": "my",
    "full_text": "အကြောင်း မူကား၊ သင်သည် လက်ျာ ဘက်၊ လက်ဝဲ ဘက်၌ တိုးပွား လိမ့်မည်။ သင် ၏အမျိုး အနွယ်သည် တပါး အမျိုးသားတို့ကို အမွေ ခံ၍ ၊ သူတို့၏ ဆိတ်ညံ သော မြို့ တို့၌ နေ ကြလိမ့်မည်။",
    "title": "လက်ယာလက်ဝဲသို့ ပြန့်ပွားမည်"
  },
  {
    "id": "MM-ISA-054-010",
    "stored_language": "my",
    "full_text": "တောင် ကြီးတို့သည် ရွေ့ ၍ ၊ တောင် ငယ်တို့သည် လှုပ်ရှား သော်လည်း ၊ ငါ ၏မေတ္တာ သည် သင် မှ မ ရွေ့ ရ။ ငါ ၏ငြိမ်သက် ခြင်း ပဋိညာဉ် လည်း မ လှုပ်ရှား ရဟု သင် ၌ သနား ခြင်းကရုဏာစိတ်ရှိတော်မူသောထာဝရဘုရား မိန့် တော်မူ၏။",
    "title": "ငါ၏မေတ္တာ မရွေ့လျားရ"
  },
  {
    "id": "MM-ISA-054-013",
    "stored_language": "my",
    "full_text": "သင် ၏သားသမီး အပေါင်း တို့သည် ထာဝရဘုရား ဆုံးမ သွန်သင်တော်မူသောသူဖြစ်၍ ၊ များ စွာသော စည်းစိမ်ချမ်းသာ နှင့် ပြည့်စုံကြလိမ့်မည်။",
    "title": "သားသမီးအားလုံးကို ထာဝရဘုရား သွန်သင်မည်"
  },
  {
    "id": "MM-ISA-054-014",
    "stored_language": "my",
    "full_text": "သင်သည် ဖြောင့်မတ် ခြင်းတရားအားဖြင့် တည် လိမ့်မည်။ ညှဉ်းဆဲ ခြင်းနှင့် ဝေး သည်ဖြစ်၍ မ ကြောက် ရ။ ထိတ်လန့် ခြင်းသည်လည်း ဝေး၍၊ သင့် အနီးသို့ မ ရောက် ရ။",
    "title": "ဖြောင့်မတ်ခြင်း၌ တည်မြဲမည်"
  },
  {
    "id": "MM-ISA-054-015",
    "stored_language": "my",
    "full_text": "ငါ ၏ အခွင့်မ ရှိဘဲ သင့်တဘက်၌ အဘယ်သူမျှနေရာ မကျရ။ နေရာကျဘူးသောသူတို့သည် သင့် ဘက် သို့ ဝင်စား ကြလိမ့်မည်။",
    "title": "သင့်ကို တိုက်ခိုက်ခြင်းသည် ငါ့ထံမှ မဟုတ်"
  },
  {
    "id": "MM-ISA-054-017",
    "stored_language": "my",
    "full_text": "သင့် တစ်ဘက် ၌ လုပ် သောလက်နက် တစုံတခုမျှ အထမ မြောက် ရ။ သင့် ကိုတရား တွေ့သောသူ မည်သည်ကား၊ အရှုံးခံရလိမ့်မည်။ ထာဝရဘုရား ၏ ကျွန် တို့သည် ထိုသို့သော အမွေကို ခံရ၍၊ ငါ့ ကြောင့် ဖြောင့်မတ် ရာသို့ ရောက်ရကြလိမ့်မည်ဟု ထာဝရဘုရား မိန့် တော်မူ၏။",
    "title": "သင့်ကို ဆန့်ကျင်သောလက်နက် မအောင်မြင်ရ"
  },
  {
    "id": "MM-ISA-055-005",
    "stored_language": "my",
    "full_text": "ကြည့်ရှုလော့။ သင်သည် မ သိ ဘူးသော လူမျိုး ကို ခေါ် လိမ့်မည်။ သင့် ကို မ သိ ဘူးသော လူမျိုး တို့သည်လည်း ၊ သင် ၏ဘုရား သခင်ထာဝရဘုရား ၊ ဣသရေလ အမျိုး၏ သန့်ရှင်း သော ဘုရားကြောင့် ၊ သင့် ထံသို့ ပြေး လာကြလိမ့်မည်။ ထိုဘုရားသည် သင် ၏ဘုန်း ကို ပွင့်စေတော်မူ၏။",
    "title": "မသိသောလူမျိုးတို့ကို ခေါ်မည်"
  },
  {
    "id": "MM-ISA-058-011",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် သင့် ကို အစဉ် ပဲ့ပြင် တော်မူ မည်။ အစာခေါင်းပါး သည် ကာလ၌ ဝ စွာ ကျွေး၍ ၊ သင် ၏အရိုး တို့ကို ခိုင်ခံ့ စေတော်မူမည်။ သင်သည် ရေ လောင်းသော ဥယျာဉ် ကဲ့သို့ ၎င်း၊ ရေ မ ပြတ် နိုင်သော စမ်း ရေ တွင်းကဲ့သို့ ၎င်း ဖြစ် လိမ့်မည်။",
    "title": "ထာဝရဘုရား အစဉ်လမ်းပြမည်"
  },
  {
    "id": "MM-ISA-058-012",
    "stored_language": "my",
    "full_text": "သင် ၏အမျိုးအနွယ်သည် ရှေး ပြိုပျက် ရာတို့ကို ပြုပြင် ကြလိမ့်မည်။ ရှေးကာလ၌တည်ဘူးသော တိုက်မြစ် များအပေါ်မှာ ထပ်ဆင့်၍ တည်ဆောက် ကြလိမ့်မည်။ သင် သည်လည်း ၊ ပြိုပျက်သော မြို့ရိုး ကို ပြုပြင် သောသူ၊ လူနေ ရာ လမ်း များကို ပြင်ဆင် သော သူဟူ၍ သမုတ် ခြင်း ကိုခံရလိမ့်မည်။",
    "title": "ပျက်စီးရာဟောင်းတို့ကို ပြန်လည်တည်ဆောက်မည်"
  },
  {
    "id": "MM-ISA-060-001",
    "stored_language": "my",
    "full_text": "သင်ထ လော့။ လင်း လော့။ သင် ၏အလင်း ရောက် လာပြီ။ ထာဝရဘုရား ၏ဘုန်း တော်သည် သင် ၏ အပေါ် မှာ ပေါ်ထွန်း လျက်ရှိ၏။",
    "title": "ထလော့၊ ထွန်းလင်းလော့"
  },
  {
    "id": "MM-ISA-060-002B",
    "stored_language": "my",
    "full_text": "သို့ သော်လည်း၊ သင် ၏အပေါ် မှာ ထာဝရဘုရား သည် ပေါ် ထွန်းတော်မူ၍ ၊ ဘုန်း တော်သည် သင် ၏အပေါ် မှာ ထင်ရှား လျက် ရှိလိမ့်မည်။",
    "title": "ထာဝရဘုရား၏ဘုန်းတော် သင့်အပေါ် ထင်ရှားမည်"
  },
  {
    "id": "MM-ISA-060-003",
    "stored_language": "my",
    "full_text": "တပါးအမျိုးသား တို့သည် သင် ၏အလင်း သို့ ၎င်း ၊ ရှင်ဘုရင် တို့သည် သင် ၌ ပေါ်ထွန်း ခြင်းအရောင် သို့ ၎င်း လာ ကြလိမ့်မည်။",
    "title": "လူမျိုးတို့သည် သင့်အလင်းသို့ လာကြမည်"
  },
  {
    "id": "MM-ISA-060-005",
    "stored_language": "my",
    "full_text": "ထိုအခါ သင် သည် ကြောက်ရွံ့ ခြင်းနှင့် ရွှင်လန်း ခြင်း ရှိလိမ့်မည်။ နှလုံး တုန်လှုပ်၍ ဝမ်းမြောက်လိမ့်မည်။ အကြောင်းမူကား၊ သမုဒ္ဒရာ ၏ကြွယ်ဝ ခြင်းသည် သင့် ဘက် သို့ ပြောင်းလဲ ၍၊ တပါးအမျိုးသား တို့၏ စည်းစိမ် သည် သင့် လက်သို့ ရောက် လိမ့်မည်။",
    "title": "မြင်၍ တောက်ပဝမ်းမြောက်မည်"
  },
  {
    "id": "MM-ISA-060-018B",
    "stored_language": "my",
    "full_text": "သင် ၏နယ် အတွင်းတွင် လုယူ ဖျက်ဆီးခြင်းမရှိရ။ သင် ၏မြို့ရိုး ကို ကယ်တင် ခြင်းဟူ၍၎င်း၊ မြို့တံခါး တို့ကို ချီးမွမ်း ခြင်းဟူ၍၎င်း သမုတ် ရ လိမ့်မည်။",
    "title": "သင့်မြို့ရိုးကို ကယ်တင်ခြင်း၊ မြို့တံခါးတို့ကို ချီးမွမ်းခြင်းဟု ခေါ်ရမည်"
  },
  {
    "id": "MM-ISA-060-019B",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် သင် ၌ ထာဝရ အလင်း ၊ သင် ၏ဘုရား သခင် သည် သင် ၏ဘုန်း အသရေဖြစ် တော်မူလိမ့်မည်။",
    "title": "ထာဝရဘုရားသည် ထာဝရအလင်းဖြစ်မည်"
  },
  {
    "id": "MM-ISA-060-020",
    "stored_language": "my",
    "full_text": "နောက် တဖန် သင် ၏နေ သည်မ ဝင် ရ။ သင် ၏ လ သည်လည်း မ ဆုတ် ရ။ ထာဝရဘုရား သည် သင် ၌ ထာဝရ အလင်း ဖြစ်တော်မူ၍ ၊ စိတ်မသာညည်းတွား ရာ ကာလ ကုန် လေပြီ။",
    "title": "သင်၏နေသည် မဝင်တော့"
  },
  {
    "id": "MM-ISA-062-003",
    "stored_language": "my",
    "full_text": "သင်သည် ထာဝရဘုရား ၏ လက် တော်၌ တင့်တယ် သော ဦးရစ် ၊ သင် ၏ဘုရား သခင်ကိုင် တော်မူသောမင်း မြောက်သရဖူ ဖြစ် လိမ့်မည်။",
    "title": "ထာဝရဘုရား၏လက်၌ ဘုန်းကျက်သရေသရဖူ"
  },
  {
    "id": "MM-ISA-065-022",
    "stored_language": "my",
    "full_text": "သူတို့သည် အိမ်ကို ဆောက် ၍ အခြား သောသူ နေ ရမည်မ ဟုတ်။ သူတို့သည် စပျစ်ဥယျာဉ်ကိုစိုက် ၍ အခြား သောသူစား ရမည်မ ဟုတ်။ ငါ ၏ လူ တို့အသက် သည် သစ်ပင် ၏အသက် ကဲ့သို့ ဖြစ်၍ ၊ သူ တို့သည် ကိုယ်ပြုစုသောအရာကို ကြာမြင့်စွာ သုံးဆောင်ရကြ လိမ့်မည်။",
    "title": "ဆောက်သောအိမ်၌ ကိုယ်တိုင်နေထိုင်ရမည်"
  },
  {
    "id": "MM-ISA-065-023",
    "stored_language": "my",
    "full_text": "ငါ ရွေးကောက် သောသူတို့ သည် အချည်းနှီး မ လုပ် မဆောင်ရကြ။ အသက် တိုသော သားကိုမ ဘွား မမြင်ရကြ။ ကိုယ်တိုင် မှစ၍ အမျိုး အနွယ်တို့သည်၊ ထာဝရဘုရား ပေးတော်မူသောကောင်းကြီး မင်္ဂလာကို ခံရသောသူ ဖြစ်ကြလိမ့်မည်။",
    "title": "အချည်းနှီး ပင်ပန်းရမည်မဟုတ်"
  },
  {
    "id": "MM-ISA-065-024",
    "stored_language": "my",
    "full_text": "ငါသည် သူတို့မခေါ် မှီ ကပင် ထူး မည်။ လျှောက် စဉ်တွင် ပင် ငါ နားထောင် မည်။",
    "title": "မခေါ်မီ ငါထူးမည်"
  },
  {
    "id": "MM-JER-015-020",
    "stored_language": "my",
    "full_text": "ငါသည်လည်း သင့် ကို ဤ လူမျိုး တဘက် ၌ ခိုင်ခံ့ သော ကြေးဝါ မြို့ရိုး ဖြစ် စေမည်။ သူတို့သည် သင့် ကို တိုက် ၍ မ နိုင် ရကြ။ ငါ သည် သင့် ကို နှုတ်ယူ ကယ်တင်ခြင်းငှါ သင့် ဘက် ၌နေမည်။",
    "title": "ခိုင်ခံ့သော ကြေးမြို့ရိုးဖြစ်စေမည်"
  },
  {
    "id": "MM-JER-017-007",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား ကို ကိုးစား သော သူ ၊ ထာဝရဘုရား ကို မိမိ ကိုးစား ရာ အကြောင်းဖြစ် စေ သောသူသည် ကောင်းကြီး မင်္ဂလာကို ခံအပ်သောသူဖြစ် ၏။",
    "title": "ထာဝရဘုရားကို ကိုးစားသူ ကောင်းချီးခံရ၏"
  },
  {
    "id": "MM-JER-029-011",
    "stored_language": "my",
    "full_text": "တဖန်မိန့် တော်မူ သည်ကား၊ ငါ သည် သင် တို့ကိုအကျိုးနည်း စေခြင်းငှာ ကြံစည်သော အကြံမဟုတ် ဘဲ၊ သင်တို့သည် မြော်လင့် သော အကျိုးကိုရ မည်အကြောင်း ၊ ငြိမ်ဝပ် စေခြင်းငှာသာ၊ သင် တို့အဘို့ ကြံစည် သော အကြံ တို့ကို ငါ သိ ၏။",
    "title": "သင့်အဖို့ ငါ၏အကြံအစည်ကို ငါသိ၏"
  },
  {
    "id": "MM-JER-031-003",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် အဝေးက ထင်ရှား ၍ မိန့်တော်မူသည်ကား၊ အကယ် စင်စစ်ထာဝရ မေတ္တာ နှင့် သင့် ကိုငါချစ် ၏။ ထိုကြောင့် ၊ ကရုဏာ ကျေးဇူးကို သင် ၌ကြာမြင့်စွာပြ ၏။",
    "title": "ထာဝရမေတ္တာနှင့် သင့်ကို ချစ်ပြီ"
  },
  {
    "id": "MM-JER-032-040",
    "stored_language": "my",
    "full_text": "သူ တို့ကို မ စွန့်ပစ် ဘဲ အစဉ်ကျေးဇူး ပြုခြင်းငှါ ၊ သူ တို့၌ ထာဝရ ပဋိညာဉ် ကို ငါထား မည်။ သူတို့သည်လည်း ငါ့ ထံ မှ မ ထွက်မသွား မည်အကြောင်း၊ ငါ့ ကိုကြောက်ရွံ့ သော သဘော နှင့် ပြည့်စုံ စေမည်။",
    "title": "ထာဝရပဋိညာဉ် ပြုမည်"
  },
  {
    "id": "MM-JER-033-003",
    "stored_language": "my",
    "full_text": "ငါ့ ကို ခေါ် လော့။ ငါထူး မည်။ ကြီး သောအရာ၊ သင်မ သိ နိုင်အောင် နက်နဲ သော အရာတို့ကို ငါပြ မည်။",
    "title": "ငါ့ကို ခေါ်လော့၊ ငါထူးမည်"
  },
  {
    "id": "MM-LAM-003-025",
    "stored_language": "my",
    "full_text": "ကိုယ်တော် ကို မြော်လင့် သောသူနှင့် ကိုယ်တော် ကို ရှာ သောသူ၏ စိတ် ဝိညာဉ်အား ထာဝရဘုရား သည် ကျေးဇူး ပြုတော်မူ၏။",
    "title": "မျှော်လင့်သောသူတို့အား ထာဝရဘုရား ကောင်းမြတ်တော်မူ၏"
  },
  {
    "id": "MM-EZK-034-026",
    "stored_language": "my",
    "full_text": "သူ တို့ကို၎င်း၊ ငါ ၏တောင် တော်ပတ်လည် ၌ ရှိသောအရပ်တို့ကို၎င်းငါကောင်းကြီး ပေး ၍ ၊ အချိန်တန် လျှင် မိုဃ်း ကိုရွာစေသဖြင့်၊ ကောင်းကြီး မိုး ရေ ကျ ရ လိမ့်မည်။",
    "title": "ကောင်းချီးမိုး ရွာသွန်းမည်"
  },
  {
    "id": "MM-NAM-001-007",
    "stored_language": "my",
    "full_text": "ထာဝရဘုရား သည် ကောင်း တော်မူ၏။ အမှု ရောက်သောအခါ ရဲတိုက် ဖြစ်တော်မူ၏။ ခိုလှုံ သောသူတို့ ကို သိ မှတ်တော်မူ၏။",
    "title": "ဒုက္ခကာလ၌ ခိုလှုံရာ"
  },
  {
    "id": "MM-ZEP-003-017",
    "stored_language": "my",
    "full_text": "သင် ၏ဘုရား သခင်ထာဝရဘုရား သည် သင့် အလယ် ၌ ရှိ၍၊ တန်ခိုး ကြီးသောဘုရားသည် သင့်ကို ကယ်တင် တော်မူ လိမ့်မည်။ သင် ၌ အားရ ၍ ဝမ်းမြောက် တော်မူလိမ့်မည်။ ချစ်ခြင်း မေတ္တာ၌ ကျိန်းဝပ် ၍၊ သီချင်း ဆို ခြင်းနှင့်တကွ သင် ၌ ဝမ်းမြောက် တော်မူလိမ့်မည်။",
    "title": "ကယ်တင်တော်မူသော တန်ခိုးရှင် သင်နှင့်အတူရှိ၏"
  },
  {
    "id": "MM-MAT-006-033",
    "stored_language": "my",
    "full_text": "ဘုရားသခင် ၏နိုင်ငံ တော်နှင့် ဖြောင့်မတ် ခြင်းတရားတော်ကို ရှေးဦးစွာ ရှာ ကြလော့။ နောက်မှ ထိုအရာ များကို ထပ် ၍ပေးတော်မူလတံ့။",
    "title": "နိုင်ငံတော်နှင့် ဖြောင့်မတ်ခြင်းကို ရှေးဦးစွာ ရှာလော့"
  },
  {
    "id": "MM-MAT-007-007",
    "stored_language": "my",
    "full_text": "တောင်း ကြလော့။ တောင်းလျှင် ရ မည်။ ရှာ ကြလော့။ ရှာလျှင် တွေ့ မည်။ တံခါးကိုခေါက် ကြလော့။ ခေါက်လျှင် ဖွင့် မည်။",
    "title": "တောင်းလော့၊ ပေးတော်မူမည်"
  },
  {
    "id": "MM-MAT-011-028",
    "stored_language": "my",
    "full_text": "ဝန်လေး ၍ ပင်ပန်း သော သူ အပေါင်း တို့၊ ငါ့ ထံသို့ လာ ကြလော့။ ငါ သည် ချမ်းသာ ပေးမည်။",
    "title": "ပင်ပန်း၍ ဝန်လေးသူတို့ ငါ့ထံလာကြလော့"
  },
  {
    "id": "MM-MAT-019-026",
    "stored_language": "my",
    "full_text": "ယေရှု သည်လည်း သူ တို့ကိုကြည့်ရှု ၍ ဤအမှု ကိုလူ မ တတ်နိုင်။ သို့သော်လည်း ဘုရားသခင် သည် ခပ်သိမ်း သော အမှုတို့ကို တတ်နိုင် တော်မူသည် ဟု မိန့် တော်မူ၏။",
    "title": "ဘုရားသခင်၌ အရာခပ်သိမ်း ဖြစ်နိုင်၏"
  },
  {
    "id": "MM-MAT-021-022",
    "stored_language": "my",
    "full_text": "ယုံကြည် ခြင်းပါလျက် ပဌနာ ပြု၍ ဆုတောင်း သမျှ တို့ကို သင်တို့သည်ရ ကြလိမ့်မည် ဟု မိန့် တော်မူ၏။",
    "title": "ယုံကြည်လျှင် ဆုတောင်းသမျှ ရရှိမည်"
  },
  {
    "id": "MM-MRK-011-024",
    "stored_language": "my",
    "full_text": "ထို့ကြောင့် ငါဆို သည်ကား၊ သင် တို့သည် ကျေးဇူးကိုရ မည်ဟု ယုံကြည် သောစိတ်နှင့် ဆုတောင်း သမျှ တို့ကို ရ ကြလိမ့်မည်။”",
    "title": "ဆုတောင်းသမျှ ရရှိပြီဟု ယုံကြည်လော့"
  },
  {
    "id": "MM-LUK-011-009",
    "stored_language": "my",
    "full_text": "တစ်ဖန်ငါ ဆို သည်ကား၊ တောင်း ကြလော့။ တောင်းလျှင် ရ မည်။ ရှာ ကြလော့။ ရှာလျှင် တွေ့ မည်။ တံခါးကိုခေါက် ကြလော့၊ ခေါက်လျှင် ဖွင့် မည်။",
    "title": "တောင်းလော့၊ ပေးတော်မူမည်"
  },
  {
    "id": "MM-LUK-012-007",
    "stored_language": "my",
    "full_text": "သင် တို့ ဆံပင် သည်လည်း အကုန်အစင် ရေတွက် လျက်ရှိ၏။ ထိုကြောင့် မ ကြောက် ကြနှင့်။ သင်တို့သည်စာငှက် အများ တို့ထက် သာ၍မြတ်ကြ၏။",
    "title": "သင့်ဆံပင်ပင် ရေတွက်ထား၏"
  },
  {
    "id": "MM-JHN-001-016",
    "stored_language": "my",
    "full_text": "ထိုသူ ၏ပြည့်စုံ ခြင်းမှ လည်းကျေးဇူး တစ်ပါး၌ ထပ်ဆင့် ၍ ကျေးဇူး တစ်ပါးကိုငါ တို့ရှိသမျှ သည်ခံရ ကြပြီ။",
    "title": "ကျေးဇူးတော်အပေါ် ကျေးဇူးတော်"
  },
  {
    "id": "MM-JHN-011-040",
    "stored_language": "my",
    "full_text": "ယေရှု ကလည်း၊ သင် သည်ယုံ လျှင် ဘုရားသခင် ၏ဘုန်း အာနုဘော်တော်ကို မြင် ရလိမ့်မည်၊ ငါပြော ပြီ မ ဟုတ်လော ဟု မိန့် တော်မူ၏။",
    "title": "ယုံကြည်လျှင် ဘုရားသခင်၏ဘုန်းကို မြင်မည်"
  },
  {
    "id": "MM-JHN-014-001",
    "stored_language": "my",
    "full_text": "တဖန်တုံယေရှုက၊ သင် တို့ စိတ် နှလုံးပူပန် ခြင်းမ ရှိစေနှင့်။ ဘုရားသခင် ကို ယုံကြည် ကြလော့။ ငါ့ ကိုလည်း ယုံကြည် ကြလော့။",
    "title": "စိတ်နှလုံး မပူပန်စေနှင့်"
  },
  {
    "id": "MM-JHN-014-013",
    "stored_language": "my",
    "full_text": "သင်တို့သည် ငါ ၏နာမ ကိုအမှီပြု လျက် ဆုတောင်း သမျှ အတိုင်း ငါပြု မည်။ အကြောင်းမူကား၊ ခမည်းတော် သည် သား တော်အားဖြင့် ဘုန်း ထင်ရှားတော်မူခြင်းရှိမည်အကြောင်း တည်း။",
    "title": "ငါ၏နာမ၌ တောင်းသမျှ ပြုမည်"
  },
  {
    "id": "MM-JHN-014-027",
    "stored_language": "my",
    "full_text": "ငြိမ်သက် ခြင်းကို သင် တို့၌ငါထား ခဲ့၏။ ငါ ၏ငြိမ်သက် ခြင်းကို သင် တို့အား ငါပေး ၏။ လောကီသား တို့ ပေး သကဲ့သို့ ငါ ပေး သည်မ ဟုတ်။ သင် တို့ စိတ် နှလုံးပူပန် ခြင်း၊ စိုးရိမ် တုန်လှုပ်ခြင်းမ ရှိစေနှင့်။",
    "title": "ငြိမ်သက်ခြင်းကို သင်တို့အား ပေးခဲ့၏"
  },
  {
    "id": "MM-JHN-015-007",
    "stored_language": "my",
    "full_text": "သင်တို့သည် ငါ ၌ တည် ၍ ငါ့ စကား သည်သင် တို့၌ တည် လျှင် ၊ သင် တို့သည်တောင်း ချင် သမျှ ကို တောင်း ၍ရ ကြလိမ့်မည်။",
    "title": "ငါ၌ တည်နေကြလော့"
  },
  {
    "id": "MM-ACT-016-031",
    "stored_language": "my",
    "full_text": "ထိုသူတို့ကလည်း ၊ သခင် ယေရှု ခရစ်ကို ယုံကြည် လော့။ ယုံကြည်လျှင်သင် နှင့် သင် ၏အိမ်သူ အိမ်သားတို့သည် ကယ်တင် ခြင်းသို့ ရောက်ကြလိမ့်မည်ဟု ပြောဆို လျက်၊",
    "title": "သခင်ယေရှုကို ယုံကြည်လော့"
  },
  {
    "id": "MM-ROM-008-028",
    "stored_language": "my",
    "full_text": "ဘုရားသခင် ကို ချစ် သောသူ တည်းဟူသောကြံစည် တော်မူခြင်းအတိုင်း ခေါ် တော်မူသောသူ တို့၏ အကျိုး ကို ခပ်သိမ်း သောအရာတို့သည် တစ်ညီတစ်ညွတ် တည်း ပြုစုကြသည်ကို ငါတို့သိ ကြ၏။",
    "title": "အရာခပ်သိမ်းသည် ကောင်းကျိုးအတွက် ဖြစ်စေ၏"
  },
  {
    "id": "MM-ROM-008-032",
    "stored_language": "my",
    "full_text": "မိမိ သား တော်ရင်း ကို မ နှမြော ဘဲ၊ ငါ တို့ရှိသမျှ အဘို့ အလိုငှာ စွန့် တော်မူသောသူ သည်၊ သား တော်နှင့်တကွ ခပ်သိမ်း သောအရာတို့ကို ငါ တို့အားမ ပေး ဘဲ အဘယ်သို့ နေတော်မူမည်နည်း။",
    "title": "မိမိသားတော်ကိုပင် ပေးတော်မူ၏"
  },
  {
    "id": "MM-1CO-002-009",
    "stored_language": "my",
    "full_text": "ကျမ်းစာ လာသည်နှင့်အညီ ၊ ဘုရားသခင် ကို ချစ် သော သူ တို့အဘို့အလိုငှာ၊ ဘုရားသခင်ပြင်ဆင် တော်မူသော အရာ တို့ကို လူ မျက်စိ ဖြင့်မ မြင် ၊ နား ဖြင့်မ ကြား ၊ စိတ် နှလုံးဖြင့် မ ကြံစည် သေး။",
    "title": "ဘုရားသခင် ပြင်ဆင်ထားသောအရာ"
  },
  {
    "id": "MM-2CO-006-018",
    "stored_language": "my",
    "full_text": "သင် တို့၏အဘ ဖြစ် မည်။ သင် တို့သည်လည်း ငါ ၏သား သမီး ဖြစ် ကြလိမ့်မည်ဟု အနန္တ တန်ခိုးနှင့် ပြည့်စုံသောထာဝရ ဘုရား မိန့် တော်မူ၏။",
    "title": "သင်တို့၏အဘ ဖြစ်မည်"
  },
  {
    "id": "MM-2CO-009-010",
    "stored_language": "my",
    "full_text": "မျိုးစေ့ ကြဲ သော သူ အားမျိုးစေ့ ကို၎င်း ၊ အစာ အာဟာရကို၎င်း၊ ပေး တော်မူသောသူ သည်၊ သင် တို့အား မျိုးစေ့ ကို ပေး ၍ ပွားများ စေတော်မူမည်။ သင် တို့၏ ဖြောင့်မတ် ခြင်းကိုလည်း ကြွယ်ဝ စေတော်မူမည်။",
    "title": "မျိုးစေ့နှင့် အစာကို ပေးတော်မူ၏"
  },
  {
    "id": "MM-EPH-002-010",
    "stored_language": "my",
    "full_text": "အဘယ်ကြောင့် နည်းဟူမူကား၊ ငါတို့သည် ကောင်း သောအကျင့်တို့ကို ကျင့် ရမည်အကြောင်း ၊ ယေရှု ခရစ် ၌ ပြုပြင်၍ ဖန်ဆင်း တော်မူရာဖြစ်ကြ၏။ ထိုကောင်းသော အကျင့် တို့၌ ငါတို့သည် ကျင်လည်ရမည် အကြောင်း၊ ဘုရားသခင် သည် ငါတို့ကို ပြင်ဆင် တော်မူနှင့်ပြီ။",
    "title": "ငါတို့သည် ဘုရားသခင်၏ လက်ရာဖြစ်၏"
  },
  {
    "id": "MM-PHP-004-006",
    "stored_language": "my",
    "full_text": "အဘယ် အမှုကိုမျှ စိုးရိမ် ခြင်းမ ရှိဘဲအရာရာ၌ ကျေးဇူး တော်ကို ချီးမွမ်းခြင်းနှင့်တကွ ဆုတောင်း ပဌနာပြုသောအားဖြင့်၊ သင် တို့တောင်းပန် လိုသောအရာများတို့ကို ဘုရားသခင် အား ကြားလျှောက် ကြလော့။",
    "title": "အဘယ်အမှုကိုမျှ မစိုးရိမ်နှင့်"
  },
  {
    "id": "MM-PHP-004-007",
    "stored_language": "my",
    "full_text": "ထိုသို့ပြုလျှင်အဘယ်သူမျှကြုံ၍မမှီနိုင်သော ဘုရားသခင် ၏ ငြိမ်သက် ခြင်းသည် ယေရှု ခရစ် အားဖြင့် သင် တို့၏စိတ် နှလုံးတို့ကို စောင့်မ လိမ့်မည်။",
    "title": "ဘုရားသခင်၏ ငြိမ်သက်ခြင်း"
  },
  {
    "id": "MM-PHP-004-019",
    "stored_language": "my",
    "full_text": "ငါ ၏ဘုရားသခင် သည် ဘုန်း အာနုဘော်၌ စံပယ်တော်မူသော စည်းစိမ် ရှိသည်အတိုင်း ၊ သင် တို့အလို ရှိသမျှ တို့ကို ယေရှု ခရစ် အားဖြင့် ပြည့်စုံ စေတော်မူလိမ့်မည်။။",
    "title": "လိုအပ်သမျှကို ဘုရားသခင် ဖြည့်ဆည်းပေးမည်"
  },
  {
    "id": "MM-2TH-003-003",
    "stored_language": "my",
    "full_text": "သို့သော်လည်း ၊ သခင် ဘုရားသည် သစ္စာ နှင့် ပြည့်စုံတော်မူ၏။ သင် တို့ကိုမြဲမြံ စေ၍ ၊ မကောင်း အမှုအရာနှင့် ကင်းလွတ်စေခြင်းငှာစောင့်မ တော်မူလိမ့်မည်။",
    "title": "ထာဝရဘုရားသည် သစ္စာရှိတော်မူ၏"
  },
  {
    "id": "MM-HEB-010-023",
    "stored_language": "my",
    "full_text": "မြော်လင့် ခြင်းအကြောင်းကို ဝန်ခံ ၍ မတိမ်းယိမ်း မရွေ့လျော့ဘဲ တည်ကြည် ကြကုန်အံ့အကြောင်းမူကား ၊ ဂတိ ထားတော်မူသော သူ သည် သစ္စာ နှင့်ပြည့်စုံတော်မူ၏",
    "title": "မျှော်လင့်ခြင်းကို မြဲမြံစွာ ကိုင်စွဲကြစို့"
  },
  {
    "id": "MM-1PE-002-009",
    "stored_language": "my",
    "full_text": "သင် တို့မူကား ၊ မှောင်မိုက် ထဲမှ အံ့ဘွယ် သော အလင်း တော်သို့ ခေါ်သွင်း တော်မူသော သူ ၏ဂုဏ် ကျေးဇူးများကို ဖေါ်ပြ စေခြင်းငှာ ၊ ရွေးချယ် တော်မူသော အမျိုး ဖြစ်ကြ၏။ မင်း စည်းစိမ်ရှိသော ယဇ် ပုရောဟိတ်မျိုး၊ သန့်ရှင်း သောလူမျိုး ၊ ပိုင်ထိုက် တော်မူသော အပေါင်း အသင်းဖြစ်ကြ၏။",
    "title": "ရွေးကောက်တော်မူသောလူမျိုး"
  },
  {
    "id": "ZM-GEN-012-002",
    "stored_language": "zom",
    "full_text": "Thupha a ngah dingin minam lian khatin nang hong bawlin, thupha hong pia-in, na min kong liansak ding a, nang in thupha na hi ding hi.",
    "title": "Minam lianpi ka suaksak ding"
  },
  {
    "id": "ZM-GEN-012-003",
    "stored_language": "zom",
    "full_text": "Nang thupha hong piate thupha ka pia ding a, nang hong samsia mi ka samsia ding hi; nang’ tung tawnin leitung innkuan khempeuh in thupha ngah ding uh hi.",
    "title": "Nang hong thupha piakte thupha ka piak ding hi"
  },
  {
    "id": "ZM-GEN-015-001B",
    "stored_language": "zom",
    "full_text": "...Lau kei in keimah in nangma’ lum ka hi hi; na thaman lian mahmah ding hi.",
    "title": "Lau kei in, kei pen nangma lum ka hi"
  },
  {
    "id": "ZM-GEN-017-002",
    "stored_language": "zom",
    "full_text": "Kei leh nang kikal-ah ka thuciamna ka bawl ding a, nang tampi tak kong phasak ding hi.",
    "title": "Nang tawh ka thuciam ka phut ding hi"
  },
  {
    "id": "ZM-GEN-017-006",
    "stored_language": "zom",
    "full_text": "Keimah in suan-le-khak tampi kong neisak ding hi; nang’ sung panin minamte ka piangsak ding a, nang’ sung panin kumpite hong piangkhia ding hi.",
    "title": "Nang hong pung sak mahmah ding hi"
  },
  {
    "id": "ZM-GEN-017-007",
    "stored_language": "zom",
    "full_text": "Nang leh nang’ khit cianga na suan-le-khakte’ tungah Pasian ka hihna ding tawntung thuciam nadingin kei leh nang leh nang’ khit cianga na suan-le-khakte’ kikal-ah amau’ khang tawntungin ka thuciamna ka kipsak ding hi.",
    "title": "Tawntung thuciam"
  },
  {
    "id": "ZM-GEN-026-004B",
    "stored_language": "zom",
    "full_text": "..na suan-le-khakte thupha ka piak bangin leitung minam khempeuh in thupha a ngah nadingun hong ngen ding uh hi.",
    "title": "Minam khempeuh in thupha ngah ding uh hi"
  },
  {
    "id": "ZM-GEN-028-014B",
    "stored_language": "zom",
    "full_text": "..Nang leh na suan-le-khakte thupha kong piak bangin leitung innkuan khempeuh in thupha a ngah nadingun hong ngen ding uh hi.",
    "title": "Leitung innkuan khempeuh in thupha ngah ding uh hi"
  },
  {
    "id": "ZM-GEN-035-011",
    "stored_language": "zom",
    "full_text": "...“Keimah in Vanglian Pasian ka hi hi: pung in la, tampi pha in; minam khat leh minamte honkhat nang’ sung panin piang ding a, nang’ sung panin kumpite piang ding hi.",
    "title": "Kei pen Vanglian Pasian ka hi"
  },
  {
    "id": "ZM-EXO-014-014",
    "stored_language": "zom",
    "full_text": "Topa in note adingin hong dosak ding a, note ahih leh na om hithiat ding uh hi bek hi.",
    "title": "Topa in nang ading hong do sak ding hi"
  },
  {
    "id": "ZM-EXO-023-020",
    "stored_language": "zom",
    "full_text": "“En un, keimah in ka bawlsa mun-ah note hong paipih ding leh lam kal-ah note hong cing dingin note’ mai-ah vantung mi khat ka sawl hi.",
    "title": "Nang hong kem dingin vantungmi ka sawl ding hi"
  },
  {
    "id": "ZM-EXO-023-025",
    "stored_language": "zom",
    "full_text": "Note in Topa na Pasian uh’ na nasem ding uh a, keimah in na an uh leh na tui uh thupha ka pia ding hi; keimah in note’ lak panin cinatna ka lakhia ding hi.",
    "title": "Topa na Pasian bia in"
  },
  {
    "id": "ZM-EXO-033-019A",
    "stored_language": "zom",
    "full_text": "“Keima’ hoihna khempeuh na mai-ah ka paisak ding a, na mai-ah keima’ min ‘Topa’ cihna ka pulak ding hi.",
    "title": "Ka hoihna nang hong lak ding hi"
  },
  {
    "id": "ZM-LEV-020-024A",
    "stored_language": "zom",
    "full_text": "‘Note in amau leitang na luah ding uh hi; bawngnawi leh khuaizu a luan’na leitang, na neih dingun note’ tungah kong pia ding hi",
    "title": "Tua gam na luah ding hi"
  },
  {
    "id": "ZM-LEV-026-009",
    "stored_language": "zom",
    "full_text": "Keimah in note ka hong pingaihsut ding a, note hong pung sakin, tampi hong phasakin, note tawh ka thuciamna ka kipsak ding hi.",
    "title": "Nang hong hehpih in hong pung sak ding hi"
  },
  {
    "id": "ZM-LEV-026-010",
    "stored_language": "zom",
    "full_text": "Note in sau veipi a kikhol a luite ne-in, note in a thak koih nadingin alui na hahsiang masa ding uh hi.",
    "title": "Anlak lui na ne lai ding hi"
  },
  {
    "id": "ZM-LEV-026-012",
    "stored_language": "zom",
    "full_text": "Keimah in note lakah omin note’ Pasian hi-in, note in keima mite na hi ding uh hi.",
    "title": "Note lakah ka pai ding hi"
  },
  {
    "id": "ZM-DEU-007-006",
    "stored_language": "zom",
    "full_text": "Bang hang hiam cih leh note in Topa note’ Pasian tungah siangtho mi na hi uh hi; lei maitang-a om mite khempeuh sung panin a neih manpha ama mi ahi dingin Topa na Pasian un note hong teel zo hi.",
    "title": "Topa a siangtho mite"
  },
  {
    "id": "ZM-DEU-007-013",
    "stored_language": "zom",
    "full_text": "...note’ suan leh khakte leh na gam sung panun a piangte, na an uh leh na leenggahtui uh leh na sathau uh, leh na ganhingte uh pungsakin, na tuu-le-keelno honte uh zong thupha pia ding hi.",
    "title": "Hong it in thupha hong pia a, hong pung sak ding hi"
  },
  {
    "id": "ZM-DEU-007-014",
    "stored_language": "zom",
    "full_text": "Midangte khempeuh sangin note thupha hong kilim piak zaw ding hi; note lak hita leh na ganhingte lak uh hita leh a nu ahi a, a pa ahi zongin a ciing om lo ding hi.",
    "title": "Mi nam dangte sangin thupha ngah zaw ding hi"
  },
  {
    "id": "ZM-DEU-007-015",
    "stored_language": "zom",
    "full_text": "Topa in note tung panin natna khempeuh lakhia  ding hi; note in na theihsa uh ahi Izipt gam-a natna siate note tungah khat zong hong tung lo ding a, ahih hangin no hong mudahte khempeuh tungah tuate tung sak ding hi.",
    "title": "Natna khempeuh pan hong hon ding hi"
  },
  {
    "id": "ZM-DEU-008-009",
    "stored_language": "zom",
    "full_text": "bangmah kisam loin, cil bawl loin an na nek nading uh leitang, a suangte sik a hihna leitang, mualte sung panin sumsan na tawh theihna uh leitang ahi gam hoih ah note hong paipih hi.",
    "title": "Gam haupi"
  },
  {
    "id": "ZM-DEU-015-006",
    "stored_language": "zom",
    "full_text": "Bang hang hiam cih leh Topa na Pasian un hong ciamsa bangin note thupha hong pia ding a, minam tampi tungah leitawi na pia ding uh hi, ahih hangin note in lei na tawi kei ding uh hi; minam tampite na  uk ding uh a, ahih hangin amaute in note hong uk lo ding uh hi.",
    "title": "A thuciam bangin thupha hong pia ding hi"
  },
  {
    "id": "ZM-DEU-028-003",
    "stored_language": "zom",
    "full_text": "Khuapi sungah thupha ngah mi na hi ding uh a, lote-ah zong  thupha ngah mi mah na hi ding uh hi.",
    "title": "Khuapi le lo ah thupha na ngah ding hi"
  },
  {
    "id": "ZM-DEU-028-004",
    "stored_language": "zom",
    "full_text": "Note’ sung pana piangte, leh na leitang pan uh a, gahte, leh na ganhing pan uh a, piang na bawngte uh pungin, na tuuhonnote uh tungah thupha om ding hi.",
    "title": "Na suan le khak thupha ngah ding hi"
  },
  {
    "id": "ZM-DEU-028-005",
    "stored_language": "zom",
    "full_text": "Na seengte uh leh na annel meekna kuangte uhah thupha om ding hi.",
    "title": "Na kawm le na an bawlna thupha ngah ding hi"
  },
  {
    "id": "ZM-DEU-028-006",
    "stored_language": "zom",
    "full_text": "Na sungtum uh ciangin thupha na ngah ding uh a, na pusuah uh ciangin zong thupha na ngah ding uh hi.",
    "title": "Na lut ciang le na pawt ciangin thupha ngah ding hi"
  },
  {
    "id": "ZM-DEU-028-007",
    "stored_language": "zom",
    "full_text": "Topa in, note langah hong pang na galte uh na mai uhah lelhna thuak sak ding hi; amaute lampi khat tawnin hong kuan ding uh a, note mai panin lam sagih tawnin taikeek ding uh hi.",
    "title": "Na galte na zo ding hi"
  },
  {
    "id": "ZM-DEU-028-008",
    "stored_language": "zom",
    "full_text": "Topa in note’ ansal tung leh na hihna khempeuh uhah thupha hong puak ding hi; Topa na Pasian un note hong piakna leitangah amah in note tungah thupha hong pia ding hi.",
    "title": "Na an inn le na nasep tungah thupha om ding hi"
  },
  {
    "id": "ZM-DEU-028-010",
    "stored_language": "zom",
    "full_text": "Topa’ min tawh note hong kisapna thu leitung mi khempeuh in thei ding uh hi; amaute in note hong kihta ding uh hi.",
    "title": "Nang pen Topa mi na hihna mi khempeuh in mu ding hi"
  },
  {
    "id": "ZM-DEU-028-011",
    "stored_language": "zom",
    "full_text": "Note piak dingin na pu na pate uh tungah Topa in a ciamna gam sungah note’ sung pana piangte, na bawng pan uh a, piangte leh na leitang pan uh a, gahte ah Topa in note nakpi takin hong hau sak ding hi.",
    "title": "Topa in hong hau sak mahmah ding hi"
  },
  {
    "id": "ZM-DEU-031-006",
    "stored_language": "zom",
    "full_text": "Thahat un la, hang un, lau kei un la, amaute kihta kei un: bang hang hiam cih leh note tawh hong paipa in Topa na Pasian uh ahi hi; note hong cimawhsak lo ding a, hong nusia lo ding hi.",
    "title": "Thahat inla hangsan in"
  },
  {
    "id": "ZM-DEU-031-008",
    "stored_language": "zom",
    "full_text": "Na mai-ah a paipa in Topa ahi hi; amah in nang tawh hong om ding a, nang hong cimawhsak loin, zong hong nusia lo ding hi; lau kei in la, lungkia kei in.",
    "title": "Topa nangma mai ah pai ding hi"
  },
  {
    "id": "ZM-DEU-033-027",
    "stored_language": "zom",
    "full_text": "Tawntung Pasian in nangma omna hi a, nangmah huh dingin tawntung baante a om hi. Amah in na mai-ah galte nawh khia-in, Susia un, ci hi.",
    "title": "Tawntung Pasian pen na bukna hi"
  },
  {
    "id": "ZM-JOS-001-005",
    "stored_language": "zom",
    "full_text": "Na nuntak sung tawntung kuamah in na mai hong khak zo lo ding hi...nang kong tamasak kei ding a, kong nusia kei ding hi.",
    "title": "Kuamah in nang hong do zo lo ding hi"
  },
  {
    "id": "ZM-JOS-001-009",
    "stored_language": "zom",
    "full_text": "Thu hong pia khin hilo ka hi hiam? Thahat in la hang in; lau kei in la, lungkia kei in; bang hang hiam cih leh na paina peuhpeuhah Topa na Pasian nang tawh hong om hi.",
    "title": "Thahat inla hangsan in"
  },
  {
    "id": "ZM-JOS-023-005",
    "stored_language": "zom",
    "full_text": "Topa na Pasian un note mai-ah amaute lehnawt ding a, note muhna panin hawl khia ding hi; Topa na Pasian un note tungah hong ciam bangin amau’ gam na luah ding uh hi.",
    "title": "Topa in na galte hawlkhia ding hi"
  },
  {
    "id": "ZM-1CH-016-034",
    "stored_language": "zom",
    "full_text": "Amah hoih ahih manin Topa tungah lungdamna ko un; bang hang hiam cih leh a itna kip a tawntungin a kho hi!",
    "title": "Topa tungah lungdamna ko un"
  },
  {
    "id": "ZM-1CH-017-008",
    "stored_language": "zom",
    "full_text": "Na paina peuhpeuh ah nang tawh kong om khin a, na mai panin na galte khempeuh ka susia hi; leitung miliante khat min bangin nang adingin min khat kong bawlsak ding hi.",
    "title": "Na pai peuhmah ah nang tawh ka om hi"
  },
  {
    "id": "ZM-JOB-008-007",
    "stored_language": "zom",
    "full_text": "Na kipat tungin a zawng ding na bat hangin mailam ah na dau pai ding hi.",
    "title": "Na tawpna lian semsem ding hi"
  },
  {
    "id": "ZM-JOB-011-016",
    "stored_language": "zom",
    "full_text": "Na lungkhamnate veng ding a, tuikhang pak bangin na phawk kha nawn kei ding hi.",
    "title": "Na gimna na mangngilh ding hi"
  },
  {
    "id": "ZM-JOB-011-017",
    "stored_language": "zom",
    "full_text": "na nuntakna in sun sangin taangzaw ding a, nuntak lungzin pen hun in phalvak sangin taangzaw ding hi.",
    "title": "Na nuntakna sunlai sangin taang zaw ding hi"
  },
  {
    "id": "ZM-JOB-011-018",
    "stored_language": "zom",
    "full_text": "Lungnuam tak leh lametna nei-in na om ding a, Pasian in nang hong hu-in tawldamna hong pia ding hi.",
    "title": "Lametna om ahih manin muanhuai takin om ding hi"
  },
  {
    "id": "ZM-JOB-011-019",
    "stored_language": "zom",
    "full_text": "Kuamah kihtak nei loin nuam takin na om ding a, mi tampi in nang ma maipha hong zong ding uh hi.",
    "title": "Lau lo in na lum ding hi"
  },
  {
    "id": "ZM-PSA-002-008",
    "stored_language": "zom",
    "full_text": "Keima tungah hong ngen in; nangma luah dingin minamte ka bawl ding a, leimong dongin nangma neihsa ka hisak ding hi.",
    "title": "Minamte na gamhluah dingin ka pia ding hi"
  },
  {
    "id": "ZM-PSA-020-004",
    "stored_language": "zom",
    "full_text": "Na Lungsim’ deihna amah in hong pia hen la, na geelna khempeuh hong tangtung sak ta hen!",
    "title": "Na lunggulhna hong tangtung sak ta hen"
  },
  {
    "id": "ZM-PSA-027-014",
    "stored_language": "zom",
    "full_text": "Topa ngak in; tha khauh in la, na lungsim hangsak in; hi hi, Topa ngak in!",
    "title": "Topa ngak in"
  },
  {
    "id": "ZM-PSA-029-011",
    "stored_language": "zom",
    "full_text": "Topa in a mite hatna pia ta hen! Topa in a mite nopna thupha pia ta hen!",
    "title": "Topa in a mite thahatna pia hi"
  },
  {
    "id": "ZM-PSA-032-008",
    "stored_language": "zom",
    "full_text": "Na paina ding lampi lakin kong hilh ding a, ka mit tawh hong enin thu kong hilh ding hi.",
    "title": "Na pai ding lampi hong hilh ding hi"
  },
  {
    "id": "ZM-PSA-034-007",
    "stored_language": "zom",
    "full_text": "Amah a zahtakte’ kim-ah Topa’ vantungmi in giahphual sat a, amaute honkhia hi.",
    "title": "Topa vantungmi in Amah a kihtate kimkot hi"
  },
  {
    "id": "ZM-PSA-034-010",
    "stored_language": "zom",
    "full_text": "Humpinelkai khang laite in kisapna leh gilkialna thuak hi; ahih hangin Topa a zongte in na hoih a kisap uh omlo hi.",
    "title": "Topa a zongte in a hoih nate tasam lo ding hi"
  },
  {
    "id": "ZM-PSA-037-004",
    "stored_language": "zom",
    "full_text": "Topa sungah lungkim in, amah in na lungsim deihna nang hong pia ding hi.",
    "title": "Topa sungah nuam sa in"
  },
  {
    "id": "ZM-PSA-037-006",
    "stored_language": "zom",
    "full_text": "Amah in na dikna khuavak bangin, na thumanna sun ni taang bangin hong lang sak ding hi.",
    "title": "Na dikna zingsang khuavak bangin taang sak ding hi"
  },
  {
    "id": "ZM-PSA-037-018",
    "stored_language": "zom",
    "full_text": "Topa in paubaang lote’ ni thei a, amau’ gamh in kip den ding hi.",
    "title": "Topa in mawhna bei mite kem hi"
  },
  {
    "id": "ZM-PSA-037-034A",
    "stored_language": "zom",
    "full_text": "Topa ngak in la ama lampi zui in, leitang luah dingin nang hong liansak ding hi.",
    "title": "Topa muang inla a lampi zui in"
  },
  {
    "id": "ZM-PSA-055-022",
    "stored_language": "zom",
    "full_text": "Topa tungah na vangik nga in, amah in nang hong huh ding hi; amah in thumante cik mahin a kilingsak ngei kei ding hi.",
    "title": "Na vangik Topa tungah nga in"
  },
  {
    "id": "ZM-PSA-081-016",
    "stored_language": "zom",
    "full_text": "Mangbuh hoihpen tawh note kong vaak dinga, suangpi pan-a khuaizu tawh note kong gil vah sak ding hi.",
    "title": "Anlum a hoih pen tawh hong vak ding hi"
  },
  {
    "id": "ZM-PSA-089-022",
    "stored_language": "zom",
    "full_text": "Galte in amah khem zo ngei lo ding a, migilote in amah zo ngei lo ding uh hi.",
    "title": "Galpa in amah zo lo ding hi"
  },
  {
    "id": "ZM-PSA-089-023",
    "stored_language": "zom",
    "full_text": "Ama mai-ah a galte ka sugawp ding a, amah a mudahte ka satpuk ding hi.",
    "title": "A galte ka susia ding hi"
  },
  {
    "id": "ZM-PSA-089-024",
    "stored_language": "zom",
    "full_text": "Amah it tawntungin, ama tungah ka thutak ding a, amah, ka gualzosak tawntung ding hi.",
    "title": "Ka cihtak itna amah tawh om ding hi"
  },
  {
    "id": "ZM-PSA-089-028",
    "stored_language": "zom",
    "full_text": "Amah ka itna, ka kipsak tawntung ding a, ama tungah ka thuciamna kip tawntung ding hi.",
    "title": "Ka itna tawntung kip ding hi"
  },
  {
    "id": "ZM-PSA-091-004",
    "stored_language": "zom",
    "full_text": "amah in a khate tawh nang hong tuam ding a, ama khate nuai-ah buk nading  na mu ding hi; ama thumanna in nang hong dalin hong hu ding hi.",
    "title": "A kha nuai ah bukna"
  },
  {
    "id": "ZM-PSA-091-011",
    "stored_language": "zom",
    "full_text": "Bang hang hiam cih leh na lampi khempeuhah nangmah hong cing dingin amah in ama vantungmi nang hong kemsak ding hi.",
    "title": "Vantungmite in hong kem ding hi"
  },
  {
    "id": "ZM-PSA-091-016",
    "stored_language": "zom",
    "full_text": "Nuntak sau tawh amah ka lungkim sak ding a, amah ka honkhia ding hi.",
    "title": "Nuntak saupi tawh lungkim sak ding hi"
  },
  {
    "id": "ZM-PSA-103-005",
    "stored_language": "zom",
    "full_text": "Muvanlai bangin ka thahat theih nadingin thupha namkim hong pia hi.",
    "title": "A hoih nate tawh lungkim sak hi"
  },
  {
    "id": "ZM-PSA-115-014",
    "stored_language": "zom",
    "full_text": "Topa in note leh na tate uh hong pung sak ta hen!",
    "title": "Nang le na tate Topa in hong pung sak ta hen"
  },
  {
    "id": "ZM-PSA-115-015",
    "stored_language": "zom",
    "full_text": "Van leh lei a bawl Topa in note thupha hong pia ta hen!",
    "title": "Piangsakpa kiang pan thupha"
  },
  {
    "id": "ZM-PSA-121-005",
    "stored_language": "zom",
    "full_text": "Topa in nangmah hong cing ding a, nangmah hong hu dingin na kiangah hong om hi.",
    "title": "Topa in nang hong kem hi"
  },
  {
    "id": "ZM-PSA-121-006",
    "stored_language": "zom",
    "full_text": "Sun-in ni in nang hong gimsak lo ding a, zan-in kha in nang hong sukha lo ding hi.",
    "title": "Sun le zan in hong susia lo ding hi"
  },
  {
    "id": "ZM-PSA-121-007",
    "stored_language": "zom",
    "full_text": "Topa in, siatna khempeuh panin nang hong hu ding a, amah in a muanhuai-in nang hong kem ding hi.",
    "title": "Siatna khempeuh pan hong kem ding hi"
  },
  {
    "id": "ZM-PSA-121-008",
    "stored_language": "zom",
    "full_text": "Topa in, tu-a kipan a tawntungin na pusuahna na sungtumna-ah nang hong  kem ding hi.",
    "title": "Na lutna le na pawtna hong kem ding hi"
  },
  {
    "id": "ZM-PSA-126-003",
    "stored_language": "zom",
    "full_text": "Topa in eite’ adingin na lianpite bawl khin ta a, eite i kipak hi.",
    "title": "Topa in eite ading na lianpi sem hi"
  },
  {
    "id": "ZM-PSA-128-002",
    "stored_language": "zom",
    "full_text": "Na khut tawh na sepsa thaman na ne ding a, na lungdamin na ma vang ding hi.",
    "title": "Na nasep gah na ne ding hi"
  },
  {
    "id": "ZM-PSA-128-005",
    "stored_language": "zom",
    "full_text": "Topa in Zion panin nang thupha hong pia hen la, na nuntak sung tawntung Jerusalem’ nopsakna mu ta in!",
    "title": "Zion pan Topa in thupha hong pia ta hen"
  },
  {
    "id": "ZM-PSA-145-009",
    "stored_language": "zom",
    "full_text": "Topa pen mi khempeuh tungah hoih a, ama bawlsate khempeuh tungah ama hehpihna om hi.",
    "title": "Topa in mi khempeuh tungah hoih hi"
  },
  {
    "id": "ZM-PRO-003-023",
    "stored_language": "zom",
    "full_text": "lungmuang takin na nungta ding a, puk nading thu bangmah om lo ding hi.",
    "title": "Lau lo in na lampi ah na pai ding hi"
  },
  {
    "id": "ZM-PRO-003-026",
    "stored_language": "zom",
    "full_text": "Bang hang hiam cih leh Topa in a muanhuai-in nang hong kem ding a, siatna hong tuak sak lo ding hi.",
    "title": "Topa nangma lamah om ding hi"
  },
  {
    "id": "ZM-PRO-008-017",
    "stored_language": "zom",
    "full_text": "Kei hong itte ka it a, kei hong zong peuhmahte in hong mu uh hi.",
    "title": "Kei hong itte ka it hi"
  },
  {
    "id": "ZM-PRO-008-019",
    "stored_language": "zom",
    "full_text": "Keimah kiang panin na ngahte uh, ngun hoihpen sangin hoihzaw a, kham hoihpen sangin zong hoihzaw lai hi.",
    "title": "Ka gah pen kham siang sangin hoih zaw hi"
  },
  {
    "id": "ZM-PRO-008-021",
    "stored_language": "zom",
    "full_text": "Kei hong itte ka hausak a, a inn dimin neih-le-lam ka pia hi.",
    "title": "Gamhluah haupi ka pia ding hi"
  },
  {
    "id": "ZM-PRO-009-011",
    "stored_language": "zom",
    "full_text": "Pilna in na khang hong khan ding a, na nuntakna hong sausak ding hi.",
    "title": "Pilna hangin na nuntak ni tam ding hi"
  },
  {
    "id": "ZM-ISA-030-021",
    "stored_language": "zom",
    "full_text": "Taklam na kihei ciang uh hita leh veilam na kihei ciang uh hita leh, Hih pen lampi hi, hih tawn un, cihna aw, na nung lam panun na bil un a za ding hi.",
    "title": "Hih pen na pai ding lampi hi"
  },
  {
    "id": "ZM-ISA-040-031",
    "stored_language": "zom",
    "full_text": "Ahih hangin Topa a ngak mite a tha uh dimkik ding a, muvanlai bangin kha tawh leengto-in, amaute tai napi-un tawl lo ding uh a, amaute lam pai napi-un gim lo ding uh hi.",
    "title": "Thahatna thak ngah ding hi"
  },
  {
    "id": "ZM-ISA-041-010",
    "stored_language": "zom",
    "full_text": "nang tawh hong om ka hih manin lau kei in, na Pasian ka hih manin lungkia kei in; nang hong thakhauh sakin kong huh ding a, nang hong hu-in ka dikna khut taklam tawh kong honkhia ding hi.",
    "title": "Lau kei in, nang tawh ka om hi"
  },
  {
    "id": "ZM-ISA-041-011",
    "stored_language": "zom",
    "full_text": "En in, nangma tunga a heh mite khempeuh maizumna kithuaksakin kikoih khong ding hi; nangmah hong dem mite pen a mawkna suakin siatna thuak ding uh hi.",
    "title": "Na galte maizum ding hi"
  },
  {
    "id": "ZM-ISA-041-012",
    "stored_language": "zom",
    "full_text": "Nangmah hong langpangte na zon’ hangin amaute na mu nawn kei ding hi; nangmah hong dote pen bangmah hi het lo ding uh hi.",
    "title": "Na galte zong taleh mu lo ding hi"
  },
  {
    "id": "ZM-ISA-041-013",
    "stored_language": "zom",
    "full_text": "Bang hang hiam cih leh keimah Topa na Pasian in na khut taklam ka len hi; Lau kei in, nangmah kong huh ding hi, nang tunga hong cipa in keimah ka hi hi.",
    "title": "Na khut hong len hi"
  },
  {
    "id": "ZM-ISA-041-015",
    "stored_language": "zom",
    "full_text": "En un, note pen, a thak, a hiam, ha a nei buhcilna-in kong bawl ding hi; note in mual liante cilin na suvui ding uh a, mual neute pen ansi bangin na gawi zan ding uh hi;",
    "title": "A thak buhcilna-in kong bawl ding hi"
  },
  {
    "id": "ZM-ISA-042-006",
    "stored_language": "zom",
    "full_text": "Keimah Topa in thumaanna tawh  nang kong sam khin hi; na khut ka lenkip ding hi. Nang hong kemin mite adingin thukhun Gentile-te adingin khuavak kong suaksak ding hi.",
    "title": "Dikna tawh nang hong sam hi"
  },
  {
    "id": "ZM-ISA-043-002",
    "stored_language": "zom",
    "full_text": "Nangmah in tuite na kantan ciangin nang tawh kong omkhawm ding a, gunte na kantan ciangin tui in hong tuum lo ding hi; mei kantanin na pai ciangin na kang kei ding a, a meikuangte in nang hong kangtum lo ding hi.",
    "title": "Tui na kantan ciangin nang tawh ka om ding hi"
  },
  {
    "id": "ZM-ISA-043-019",
    "stored_language": "zom",
    "full_text": "En un, a thak na khat ka bawl hi; tu-in hong piang khia hi, note in thei lo na hi uh hiam? Gam lakah lam lianpi khat ka bawl ding a, sehnel gam sungah gunte ka bawl ding hi.",
    "title": "Na thak khat ka sem ding hi"
  },
  {
    "id": "ZM-ISA-044-003",
    "stored_language": "zom",
    "full_text": "Bang hang hiam cih leh a dangtak leitang tungah tui ka sung ding a, leikeu tungah lui tui ka luangsak ding hi; na suan leh khakte tungah ka Kha ka pia ding a, na tu na tate tungah ka thupha ka pia ding hi.",
    "title": "A dangtak lei tungah tui ka sung ding hi"
  },
  {
    "id": "ZM-ISA-045-002",
    "stored_language": "zom",
    "full_text": "Nangma mai-ah kei pai-in mualte zalhmai-in, sumngo kongkhakte satzan-in a sikzawlte ka sattan ding hi.",
    "title": "Nangma mai ah pai in mualte ka phiat ding hi"
  },
  {
    "id": "ZM-ISA-049-015",
    "stored_language": "zom",
    "full_text": "Ahih hangin Topa in, “Ama gilsung pan-a a suak nau hehpih lo ding zahin nupi khat in ama nawi a teep naungek mangngilh thei ding ahi hiam? Hihte nangawn in mangngilh kha thei ding hi, ahi zongin ke’n kong mangngilh kei ding hi.",
    "title": "Nang ka hong mangngilh kei ding hi"
  },
  {
    "id": "ZM-ISA-049-016",
    "stored_language": "zom",
    "full_text": "...Ka khut peekte sungah nang kong gelh khin zo a, na kulhpite ka mai- ah om den hi.",
    "title": "Ka khut sungah nang hong gelh khin hi"
  },
  {
    "id": "ZM-ISA-054-002",
    "stored_language": "zom",
    "full_text": "Na buk mun khan in la, na teen’na puanbukte kizalsak in; cil bawl kei in, na khaute sau sak in la, na khetphim te kip sak in.",
    "title": "Na puanbuk mun zaizaw sak in"
  },
  {
    "id": "ZM-ISA-054-003",
    "stored_language": "zom",
    "full_text": "Bang hang hiam cih leh taklam leh veilamah nangmah kizeelin, na suan le khakte in minamte luah ding uh a, a ki nusia khuapite mi tawh dimsak ding uh hi.",
    "title": "Taklam le veilam ah na zaizel ding hi"
  },
  {
    "id": "ZM-ISA-054-010",
    "stored_language": "zom",
    "full_text": "...mual liante kihemin, mual neute a kikhin zongin nang kiang panin ka itna kip paikhia ngei lo ding a, na nopsakna ding keima thuciamna kiin lo ding hi, nang hong hehpih Topa in ci hi.",
    "title": "Ka itna kihekhia lo ding hi"
  },
  {
    "id": "ZM-ISA-054-013",
    "stored_language": "zom",
    "full_text": "Topa in na tapate khempeuh hilh ding a, na tapate daupai mahmah ding hi.",
    "title": "Na tate khempeuh Topa in hilh ding hi"
  },
  {
    "id": "ZM-ISA-054-014",
    "stored_language": "zom",
    "full_text": "Thumanna tawh nang hong kikipsak ding hi; nenniamna tawh na kigamla ding a, nang na lau kei ding hi; kihtakna tawh na kigamla ding a, nang nai-ah hong pai lo ding hi.",
    "title": "Dikna sungah kip ding hi"
  },
  {
    "id": "ZM-ISA-054-015",
    "stored_language": "zom",
    "full_text": "Mi khatpeuh in kidona  a pian’sak leh, tua pen keima kiang pan hilo hi; note tawh kidona a piangsak peuhmah note’ hangin puk ding hi.",
    "title": "Nang hong dohna pen kei kiang pan hi lo hi"
  },
  {
    "id": "ZM-ISA-054-017",
    "stored_language": "zom",
    "full_text": "nangmah do nading a, a kibawl hiam peuhmah mavang lo ding a, thukhenna sungah nangma langa a pang mi khempeuh na nial gawp zo ding hi. Hih in, Topa’ na- semte’ gamluah leh keima kiang pan-in amaute’ dikna a kilahna ahi hi.",
    "title": "Nang a hong do namsau peuhmah zo lo ding hi"
  },
  {
    "id": "ZM-ISA-055-005",
    "stored_language": "zom",
    "full_text": "En un, note in na theih loh uh minamte na  sam ding uh a, amah in note hong mithang sak zo ahih manin, Topa na Pasian leh Israelte’ Siangtho Pa’ hangin note hong thei lo minamte note kiangah hong tai ding uh hi.",
    "title": "Na theih lo minamte na sam ding hi"
  },
  {
    "id": "ZM-ISA-058-011B",
    "stored_language": "zom",
    "full_text": "A cidam a thahatin kong om sak ding hi. Tui tampi a ngah tawntung huan, a kang ngei lo ciktui tawh na kibang ding uh hi.",
    "title": "A cidam a thahatin kong om sak ding hi"
  },
  {
    "id": "ZM-ISA-058-012",
    "stored_language": "zom",
    "full_text": "Tang lai-a a kisia na munte uh na lamkik ding uh a, khang tampi sung a kisia bulpite na dingtosak kik ding uh hi; note pen, kulhsia a puahkik, teen’ na- dingin mun siate a ngei a bangsak kikte hong kici ding hi.",
    "title": "Tanglai a kisia munte lampha kik ding hi"
  },
  {
    "id": "ZM-ISA-060-001",
    "stored_language": "zom",
    "full_text": "...tho in la, sun nitaang bang in! Topa minthan’na in nangam tung hong taan’ zo hi.",
    "title": "Tho inla taang in"
  },
  {
    "id": "ZM-ISA-060-002",
    "stored_language": "zom",
    "full_text": "Khuamial in leitung tuam a, minam dangte khuamial in tuamcip ding a, ahi zongin nangma tungah Topa’ khuavak hong taang ding hi. Ama minthan’na in nang hong ompih ding hi.",
    "title": "Khuamial in leitung tuam hi"
  },
  {
    "id": "ZM-ISA-060-003",
    "stored_language": "zom",
    "full_text": "Nangma khuavak sungah minam dangte hong pai ding uh a, nangma taan’khiatna sungah kumpite hong pai ding uh hi.",
    "title": "Minamte na khuavak ah hong pai ding hi"
  },
  {
    "id": "ZM-ISA-060-005",
    "stored_language": "zom",
    "full_text": "...bang hang hiam cih leh tuipi tung tawnin nangma tungah van hong kipuak ding a, minamte’ hauhna khempeuh nangma tungah hong tung ding hi.",
    "title": "Na mu ding a, na taang ding hi"
  },
  {
    "id": "ZM-ISA-060-018",
    "stored_language": "zom",
    "full_text": "Na gam sungah ngongtatna kiza nawn lo ding a, na gam sungah siatmai-na leh suksiatna om nawn lo ding hi; nangmah  in na kulhte pen hotkhiatna, na kulh kongpite pen phatna, na ci ding hi.",
    "title": "Siatmaina leh suksiatna om nawn lo ding hi"
  },
  {
    "id": "ZM-ISA-060-019B",
    "stored_language": "zom",
    "full_text": "Topa pen a tawntung nangma khuavak hi ding a, na Pasian pen nangma minthan’na hi ding hi.",
    "title": "Topa pen na tawntung khuavak hi ding hi"
  },
  {
    "id": "ZM-ISA-062-003",
    "stored_language": "zom",
    "full_text": "Nang pen, Topa khut sunga hoihna lukhu, na Pasian khut sunga kumpi lukhu tawh na kibang ding hi.",
    "title": "Topa khut sungah minthanna lukhu"
  },
  {
    "id": "ZM-ISA-065-022B",
    "stored_language": "zom",
    "full_text": "keima teel mite in amau khut tawh a sepsa nate lungdamin ne suak ding uh hi.",
    "title": "Amau khut tawh a sepsa nate lungdamin ne suak ding uh hi"
  },
  {
    "id": "ZM-ISA-065-023",
    "stored_language": "zom",
    "full_text": "Amaute in  a mawkna dingin na sem lo ding uh a, lungkham nadingin ta nei lo ding uh hi; bang hang hiam cih leh amaute pen Topa’ thupha piak suan le khakte hi ding uh a, amau’ tate amaute tawh nungta khawm ding uh hi.",
    "title": "A mawkna in sem lo ding hi"
  },
  {
    "id": "ZM-ISA-065-024",
    "stored_language": "zom",
    "full_text": "Amaute in hong sap ma-in ke’n ka dawng ding a, thu a gen laitakun ka za ding hi.",
    "title": "A sap ma un ka dawng ding hi"
  },
  {
    "id": "ZM-JER-017-007",
    "stored_language": "zom",
    "full_text": "Topa muangin, Topa a beel mi in thupha a ngah hi.",
    "title": "Topa a muangpa thupha ngah hi"
  },
  {
    "id": "ZM-JER-029-011",
    "stored_language": "zom",
    "full_text": "Bang hang hiam na cih uh leh Topa in kong cih-inah, note’ mai lamah lametna kong piak ding, na siat nading uh hi loin na phattuam nading uh geelna ka neihte kei bek in ka thei hi.",
    "title": "Nang ading ka ngiimna ka thei hi"
  },
  {
    "id": "ZM-JER-032-040",
    "stored_language": "zom",
    "full_text": "Amaute’ tungah a tawntungin hoihna ka bawl det nadingin amaute tawh tawntung thuciamna khat ka bawl ding hi. Kei’ kiang panin a kiheikhiat loh nadingun amaute’ sungah kei hong zahtakna lungsim ka koih ding hi.",
    "title": "Tawntung thuciam ka bawl ding hi"
  },
  {
    "id": "ZM-LAM-003-025",
    "stored_language": "zom",
    "full_text": "Amah a muang khempeuh adingin Topa in a hoih hi.",
    "title": "Topa in Amah a lam-en mite tungah hoih hi"
  },
  {
    "id": "ZM-EZK-034-026",
    "stored_language": "zom",
    "full_text": "A maute thupha pia-in ka mual siangtho kiim-ah ka om sak ding hi. A kisap hun hunin thupha guahtui ka zusak ding hi.",
    "title": "Thupha guah hong zu ding hi"
  },
  {
    "id": "ZM-NAM-001-007",
    "stored_language": "zom",
    "full_text": "Topa hoih hi; lungkham hunin a mite huh a, amah a bel mite lim takin kem hi.",
    "title": "Haksat hun a bukna"
  },
  {
    "id": "ZM-ZEP-003-017",
    "stored_language": "zom",
    "full_text": "Topa na Pasian un note hong ompih a, ama vangliatna in hong gualzo sak hi. Note tung- ah Topa lungkimding a, ama itna tawh hong thak bawl ding hi. Note hangin Topa lungdamin la sa ding a,",
    "title": "A honkhia thei Vanglianpa nang tawh om hi"
  },
  {
    "id": "ZM-MAT-006-033",
    "stored_language": "zom",
    "full_text": "Pasian’ Gam leh ama dikna zong masa un. Na zon’ uh leh, tua na khempeuh a hong pia thuah ding hi.",
    "title": "A gam le a dikna masain zong un"
  },
  {
    "id": "ZM-MAT-007-007",
    "stored_language": "zom",
    "full_text": "Ngen un.Na nget uh leh, hong pia ding hi. Zong un. Na zon’ uh leh, na mu ding uh hi. Kongkhak na kiu un. Na kiuh uh leh, hong hon’ ding hi.",
    "title": "Ngen un, kipia ding hi"
  },
  {
    "id": "ZM-MAT-019-026",
    "stored_language": "zom",
    "full_text": "... “Mihingte’ hihzawh ding hi lo mah hi; ahi zongin Pasian in na khempeuh hihthei hi,”",
    "title": "Pasian ading na khempeuh piang thei hi"
  },
  {
    "id": "ZM-MAT-021-022",
    "stored_language": "zom",
    "full_text": "Upna tawh thu na nget uh leh, na nget khempeuh uh na ngah ding uh hi, a ci hi.",
    "title": "Na up uh leh na nget khempeuh ngah ding uh hi"
  },
  {
    "id": "ZM-LUK-012-007",
    "stored_language": "zom",
    "full_text": "Na lutung uha om na sammal zah ciat nangawn uh Pasian in thei khin hi. Note lunghimawh kei un. Gitta tampi sangin na manphazaw ciat uh hi .",
    "title": "Na sam zong kisim khin hi"
  },
  {
    "id": "ZM-JHN-001-016",
    "stored_language": "zom",
    "full_text": "Ama kicin’na pan i ngah heh- pihna in khat banah khat i ngah sawnsawn hi.",
    "title": "Hehpihna tungah hehpihna"
  },
  {
    "id": "ZM-JHN-011-040",
    "stored_language": "zom",
    "full_text": "Zeisu in, “Nang na up leh, Pasian’ minthan’na na um ding hi, hong ci zo hilo ka hi hiam? a ci hi.",
    "title": "Na up leh Pasian minthanna"
  },
  {
    "id": "ZM-JHN-014-001",
    "stored_language": "zom",
    "full_text": "Zeisu in, “Note lungmang kei un; Pasian um un la, kei zong hong um un.",
    "title": "Na lungtang buai kei hen"
  },
  {
    "id": "ZM-JHN-014-027",
    "stored_language": "zom",
    "full_text": "Nopna note kong pia hi; keima nopna kong pia hi. Leitung mite in a piak bangin kong pia kei hi. Na Lungmang kei un la, na lau kei un.",
    "title": "Lungnopna note kiangah ka pia hi"
  },
  {
    "id": "ZM-JHN-015-007",
    "stored_language": "zom",
    "full_text": "Kei sungah na om uh a, ka thu in note sungah a om leh, na ngetpeuh peuh uh na ngah ding uh hi.",
    "title": "Kei sungah omden un"
  },
  {
    "id": "ZM-ACT-016-031",
    "stored_language": "zom",
    "full_text": "“Topa Zeisu na up leh, nangmah tawh, na innkuanpihte tawh gupna na ngah ding uh hi,”",
    "title": "Topa Zeisu um in"
  },
  {
    "id": "ZM-ROM-008-028",
    "stored_language": "zom",
    "full_text": "Pasian a it mite ahi uh, a geelna banga a sap mite adingin na khem peuh in hoih nadingin apiang uh hi.",
    "title": "Na khempeuh hoihna dingin nasem khawm hi"
  },
  {
    "id": "ZM-ROM-008-032",
    "stored_language": "zom",
    "full_text": "Ama Tapa khat bek haza lo a, eite khempeuh ading a piapa in man ngen loin nate khempeuh ama Ta tawh hong pia khawm loin a om ding hiam?",
    "title": "A Tapa nangawn hong pia hi"
  },
  {
    "id": "ZM-2CO-006-018",
    "stored_language": "zom",
    "full_text": "Note’ Pasian ka hi ding hi, Note zong ka tanu ka tapa na hi ding uh hi, Vanglian Topa in a ci hi.",
    "title": "Note Pa ka hi ding hi"
  },
  {
    "id": "ZM-2CO-009-010",
    "stored_language": "zom",
    "full_text": "Khaici vawhte’ khaici ahi zongin, nek theih an ahi zongin a piapa in note vawh ding khaici hong pia a, a khangsak ding a, note dikna’ gahte a tamsak ding hi.",
    "title": "Khaici le an hong pia hi"
  },
  {
    "id": "ZM-EPH-002-010",
    "stored_language": "zom",
    "full_text": "Bang hang hiam na cih uh leh, eite in gamtat hoih i gamtat nadingin Khazih Zeisu sungah a pian’sak ama bawlsa i hi hi. tua gamtatna pha eite in i gamtat nadingin Pasian in tua gamtatna a na siam khol zo hi.",
    "title": "Eite pen Pasian khut nasep i hi hi"
  },
  {
    "id": "ZM-PHP-004-006",
    "stored_language": "zom",
    "full_text": "Bangmah thu-ah lungmang loin, na khempeuh ah hehpihna phatin na nget nopnate uh Pasian kiangah na ko un.",
    "title": "Bangmah lungkham kei un"
  },
  {
    "id": "ZM-PHP-004-007",
    "stored_language": "zom",
    "full_text": "...kuamah in a tel zawh loh Pasian’ nopna in Khazih Zeisu sungah note lungsim uh leh na ngaihsutnate uh hong keem ding hi.",
    "title": "Pasian lungnopna"
  },
  {
    "id": "ZM-PHP-004-019",
    "stored_language": "zom",
    "full_text": "Ka Pasian in ama vangliatna tawh kipawl hauhna a om mah bangin, note kisapna khempeuh Khazih Zeisu sungah hong kicingsak ding hi.",
    "title": "Pasian in na kisap khempeuh hong pia ding hi"
  },
  {
    "id": "ZM-2TH-003-003",
    "stored_language": "zom",
    "full_text": "Ahih hangin Topa in midik hi a, note hong kipsakin thu hoih lote tawh hong kipelhsak ding hi.",
    "title": "Topa pen a cihtakpa hi"
  },
  {
    "id": "ZM-HEB-010-023",
    "stored_language": "zom",
    "full_text": "Lametna thu tawh kipawl i man’nate sawisak loin lenkip ni. Bang hang hiam na cih uh leh, thuciamna a koihpa in thuman mi ahi hi.",
    "title": "I lametna kip takin len ni"
  },
  {
    "id": "ZM-1PE-002-009",
    "stored_language": "zom",
    "full_text": "Note na hih uh leh, khuamial sung pan a lamdang khuavak sungah a hong sampa’ vanglian hehpihna na lahkhiat nadingun, a hong teel mi pawl, man’na nuam a nei siampi pawl, mi siangtho  pawl, Pasian in a uk, a neih mi pawlte na hi uh hi.",
    "title": "A teelmi minam"
  }
]
$approved_emphasis$::jsonb;
 catalog_titles integer;
 assigned_cards integer;
begin
 lock table public.verse_assignments in exclusive mode;
 drop trigger if exists immutable_assignment on public.verse_assignments;
 update public.verse_translations t
 set highlighted_phrase=e.title
 from jsonb_to_recordset(approved_titles) as e(id text,stored_language text,full_text text,title text)
 where t.language_code=e.stored_language and t.full_text=e.full_text
 and t.highlighted_phrase is distinct from e.title;
 get diagnostics catalog_titles = row_count;

 with corrected as (
  select a.id, jsonb_object_agg(s.key,
   case when e.title is not null
    then jsonb_set(s.value,'{highlighted_phrase}',to_jsonb(e.title),true)
    else s.value end) as snapshot
  from public.verse_assignments a
  cross join lateral jsonb_each(a.translations_snapshot) as s(key,value)
  left join jsonb_to_recordset(approved_titles) as e(id text,stored_language text,full_text text,title text)
   on e.stored_language=case when s.key in ('mm','my') then 'my'
                             when s.key in ('zm','zom') then 'zom' else s.key end
   and e.full_text=s.value->>'full_text'
  group by a.id
 )
 update public.verse_assignments a set translations_snapshot=c.snapshot
 from corrected c where a.id=c.id and a.translations_snapshot is distinct from c.snapshot;
 get diagnostics assigned_cards = row_count;
 raise notice 'Corrected % catalog titles and % assigned cards. Verse text, IDs, references, and languages are unchanged.', catalog_titles,assigned_cards;
create trigger immutable_assignment before update or delete on public.verse_assignments
 for each row execute function public.deny_assignment_change();
end;
$correct_emphasis$;
commit;
