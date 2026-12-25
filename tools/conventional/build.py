"""Extract the ELTC directory. All coordinates are in PDF points, one-based pages."""
import hashlib
import json
from pathlib import Path
import re
import sys
from collections import Counter
import pymupdf as fitz

ROOT = Path('data/book-slices/conventional-ac-tsd')
EDITION = '4686ad792bafdfc882e97dde804a99f0dadc75081e8eab0553a57d9724db0cc8'
# Original circuits, figures and tables with merged cells. Preserve labels
# alongside the drawings. Text within these regions goes into the search index.
# Each tuple holds a clip, first and last text baselines, and caption.
FIGURES = {
 1:[((65,199,560,448),199,448,'ELTC Uslapur · AC locomotives')],
 7:[((49,96,563,716),95,720,'WAG-5, WAM-4 (6P) & WAG-7 · 1–14')],
 8:[((49,68,563,253),50,253,'WAG-5, WAM-4 (6P) & WAG-7 · 15–17'),
    ((49,300,563,721),300,730,'WAP-1 & WAP-4 · 1–13')],
 9:[((49,68,563,204),50,225,'WAP-1 & WAP-4 · 14–17')],
 13:[((120,67,530,350),67,350,'Mechanical QLM'),((120,361,530,642),361,642,'Other relays')],
 18:[((85,289,568,701),290,720,'Tripping · ICDJ, no tension, A, B, O')],
 19:[((85,69,568,211),60,211,'Tripping · Operation 1 & 2')],
 20:[((88,154,564,592),154,592,'ICDJ · DJ control circuit (ABB)')],
 25:[((230,413,425,710),413,710,'Operation A')],
 27:[((280,235,396,549),235,549,'Operation B')],
 30:[((231,221,340,511),221,511,'Operation O')],
 32:[((66,354,571,552),354,552,'PC-8 relay')],
 33:[((66,75,571,284),75,284,'WOAMA & COMET relays'),((266,408,376,716),408,716,'Operation 1')],
 35:[((231,414,345,688),414,688,'Operation 2')],
 41:[((87,223,561,595),223,595,'TLTE · GR not progressing')],
 45:[((156,136,517,402),135,402,'TLTE · GR progressing')],
 48:[((85,443,562,568),443,568,'HMCS-1 & HMCS-2 · positions')],
 50:[((85,222,562,313),222,313,'HMCS positions · 23385 onwards'),
     ((85,361,492,601),361,601,'GR · Auto regression')],
 64:[((86,94,553,286),94,286,'Reverser J-1 & J-2'),((86,310,553,504),310,504,'Reverser · dead loco'),
     ((86,527,553,723),527,723,'CTF-1, CTF-2 & CTF-3')],
 65:[((87,60,525,661),60,661,'Static converter')],
 70:[((60,112,565,290),112,290,'Siemens · LED and scroll displays')],
 72:[((46,112,570,326),112,326,'Auto Meter · Kit')],
 74:[((51,95,561,290),95,290,'Auto Meter · Generec')],
 76:[((52,130,545,339),130,339,'Hind Rectifier')],
 77:[((48,320,560,428),320,428,'HRAVT · switch positions')],
 79:[((125,386,487,483),386,483,'VFD · switch positions')],
 80:[((87,151,490,396),151,396,'Unified static converter · LED indications')],
 82:[((87,69,481,275),69,275,'SIV · functional parameters')],
 85:[((81,103,535,290),103,290,'Medha · display unit')],
 90:[((72,150,540,315),150,315,'Stesalit · display unit')],
 93:[((34,110,570,298),110,298,'ADCFDS · display unit')],
 95:[((80,85,532,535),85,535,'VCD · indications and responses')],
 96:[((80,100,581,678),100,678,'MU / Consist · defects and precautions')],
 97:[((80,103,576,441),103,441,'Equipment specifications')],
 99:[((62,115,608,470),115,470,'Programme switches · WAM-4, WAG-5, WAG-7')],
 100:[((47,79,563,327),79,327,'HMCS · contactors and indications'),
      ((79,345,535,605),345,605,'HMCS · WAG-5, 23385 onwards')],
 101:[((25,80,590,434),80,434,'Cantilever assembly')],
 102:[((86,122,467,376),122,376,'Pantograph · roof components')],
 103:[((78,69,444,390),69,390,'Pantograph · Fig. 1')],
}

def render(doc):
    media=ROOT/'media'
    media.mkdir(exist_ok=True,parents=True)
    def save(p,scale,clip=None):
        data=p.get_pixmap(matrix=fitz.Matrix(scale,scale),clip=clip).tobytes('jpg',jpg_quality=90)
        assert len(data)<1800*1024
        key=hashlib.sha256(data).hexdigest()
        (media/(key+'.jpg')).write_bytes(data)
        return key
    pages=[]
    figures={}
    for n,p in enumerate(doc,1):
        fitz.TOOLS.set_graphics_min_line_width(1.35 if n in (45,50,101) else 0)
        pages.append(dict(number=n,sourceMediaId=save(p,2.3),printed=n,figureOnly=n in [103,104],needsReview=False))
        for clip,low,high,label in FIGURES.get(n,[]):
            x,y,r,b=clip
            for block in p.get_text('dict',flags=0)['blocks']:
                for line in block['lines']:
                    if low<=round(line['spans'][0]['origin'][1])<=high:
                        assert fitz.Rect(x-1,y-1,r+1,b+1).contains(fitz.Rect(line['bbox'])),(n,line['bbox'])
            figures[f'{n}-{low}']=save(p,3.5,fitz.Rect(clip))
    fitz.TOOLS.set_graphics_min_line_width(0)
    (ROOT/'images.json').write_text(json.dumps(dict(pages=pages,figures=figures)))
    print(len(pages),'originals,',len(figures),'illustrations')

# Each topic begins at a particular baseline, not necessarily a new page.
CHAPTERS=[
('Directory & standard instructions','परिचय और सामान्य निर्देश',[
 (1,0,'AC locomotives · About the directory','एसी लोको · डायरेक्टरी का परिचय'),
 (3,0,'Instructions for the loco pilot and LC','लोको पायलट और LC के लिए निर्देश')]),
('Locomotive comparisons','लोको की तुलना',[
 (7,0,'WAG-5, WAM-4 (6P) & WAG-7','WAG-5, WAM-4 (6P) और WAG-7'),
 (8,270,'WAP-1 & WAP-4','WAP-1 और WAP-4')]),
('Tripping · Relay target indication','ट्रिपिंग · रिले टारगेट संकेत',[
 (10,0,'Red target · QLM and associated relays','लाल टारगेट · QLM और संबंधित रिले'),
 (13,0,'Mechanical QLM and relay reset','मैकेनिकल QLM और रिले रीसेट'),
 (14,0,'QLA, QOA and auxiliary motors','QLA, QOA और सहायक मोटर'),
 (16,120,'QOP & QRSI','QOP और QRSI')]),
('Tripping · Symptoms and circuits','ट्रिपिंग · लक्षण और सर्किट',[
 (18,0,'No relay target · Checking sequence','रिले टारगेट नहीं दिखा · जाँच क्रम'),
 (20,0,'ICDJ · LSDJ remains glowing','ICDJ · LSDJ जलता रहता है'),
 (24,365,'No tension on line · UA','लाइन पर वोल्टेज नहीं · UA'),
 (25,360,'Operation A · ARNO & QCVAR','ऑपरेशन A · ARNO और QCVAR'),
 (27,0,'Operation B · MVSL','ऑपरेशन B · MVSL'),
 (30,0,'Operation O · BLVMT and blowers','ऑपरेशन O · BLVMT और ब्लोअर'),
 (32,350,'PC-8, WOAMA and COMET relays','PC-8, WOAMA और COMET रिले'),
 (33,350,'Operation 1 · First traction notch','ऑपरेशन 1 · पहला ट्रैक्शन नॉच'),
 (35,330,'Operation 2 · Six traction notches','ऑपरेशन 2 · छह ट्रैक्शन नॉच'),
 (38,0,'TWAC · Tripping without apparent cause','TWAC · बिना स्पष्ट कारण ट्रिपिंग')]),
('Traction failures','ट्रैक्शन की खराबियाँ',[
 (40,0,'TLTE · GR not progressing','TLTE · GR आगे नहीं बढ़ता'),
 (43,215,'Relay wedging precautions','रिले वेजिंग की सावधानियाँ'),
 (45,0,'TLTE · GR progressing','TLTE · GR आगे बढ़ता है'),
 (46,250,'Loss of tractive effort after rheostatic braking','रियोस्टेटिक ब्रेकिंग के बाद ट्रैक्शन नहीं'),
 (47,210,'LSP & ammeters · Up to 23384','LSP और एमीटर · 23384 तक'),
 (49,0,'LSP & ammeters · 23385 onwards','LSP और एमीटर · 23385 से आगे'),
 (50,330,'GR auto regression · Lower and higher notches','GR ऑटो रिग्रेशन · निचले और ऊपरी नॉच'),
 (51,280,'Traction motor, axle and MU failures','ट्रैक्शन मोटर, एक्सल और MU दोष')]),
('Pneumatic and electrical failures','न्यूमैटिक और इलेक्ट्रिकल खराबियाँ',[
 (52,0,'MR, RS, BP and loco brakes','MR, RS, BP और लोको ब्रेक'),
 (56,200,'Vacuum and WAP-4 ACP','वैक्यूम और WAP-4 ACP'),
 (57,0,'Pantograph and DJ','पैंटोग्राफ और DJ'),
 (58,440,'Auxiliaries and CCA fuse','सहायक उपकरण और CCA फ्यूज़'),
 (60,220,'Pilot lamps, blowers, LSGR and LSCHBA','पायलट लैंप, ब्लोअर, LSGR और LSCHBA'),
 (61,0,'CPA, lighting and cab equipment','CPA, लाइट और कैब उपकरण'),
 (62,220,'LSB, LSRSI and fuses','LSB, LSRSI और फ्यूज़'),
 (64,0,'Reverser and CTF diagrams','रिवर्सर और CTF के चित्र')]),
('Static converter · SIV','स्टैटिक कन्वर्टर · SIV',[
 (65,0,'SIV · ICDJ, TWAC and tripping','SIV · ICDJ, TWAC और ट्रिपिंग'),
 (67,130,'SIV · Operations A, B, O, I and II','SIV · ऑपरेशन A, B, O, I और II'),
 (67,680,'SIV · QCON, CCA, compressors and blowers','SIV · QCON, CCA, कंप्रेसर और ब्लोअर'),
 (70,0,'Siemens · Display and faults','Siemens · डिस्प्ले और दोष'),
 (72,0,'Auto Meter (KIT2/3) · Fault indications','Auto Meter (KIT2/3) · दोष संकेत'),
 (74,0,'Auto Meter (Generec) · Fault indications','Auto Meter (Generec) · दोष संकेत'),
 (76,0,'Hind Rectifier · Display and switches','Hind Rectifier · डिस्प्ले और स्विच'),
 (78,0,'VFD · Fault codes and switch positions','VFD · दोष कोड और स्विच पोज़िशन'),
 (80,0,'Unified SIV · LED indications','यूनिफाइड SIV · LED संकेत'),
 (82,0,'Unified SIV · Parameters and fault display','यूनिफाइड SIV · पैरामीटर और फॉल्ट डिस्प्ले')]),
('Microprocessor locomotives','माइक्रोप्रोसेसर लोको',[
 (85,0,'Medha · Display messages','मेधा · डिस्प्ले संदेश'),
 (90,0,'Stesalit · FDCS-9648','स्टेसालिट · FDCS-9648'),
 (93,0,'ADCFDS · Display messages','ADCFDS · डिस्प्ले संदेश'),
 (94,0,'Microprocessor loco · ICDJ and TLTE','माइक्रोप्रोसेसर लोको · ICDJ और TLTE')]),
('Annexures and technical reference','परिशिष्ट और तकनीकी संदर्भ',[
 (95,0,'A · Vigilance Control Device (VCD)','A · विजिलेंस कंट्रोल डिवाइस (VCD)'),
 (96,0,'B · MU / Consist and leading loco','B · MU / कंसिस्ट और लीडिंग लोको'),
 (97,0,'C · Equipment specifications','C · उपकरणों के तकनीकी विवरण'),
 (98,0,'Relay symbols and functions','रिले के संकेत और कार्य'),
 (99,0,'Programme switches and HMCS positions','प्रोग्राम स्विच और HMCS पोज़िशन'),
 (100,680,'Cantilever and pantograph parts','कैंटिलीवर और पैंटोग्राफ के भाग')])]


# First baseline of each defect in a two-column observation / action layout.
# Left-cell continuations are part of the same heading. The following column
# must be read independently rather than zipped together line by line.
PAIRS={
 11:(280,740,[580]),12:(280,630,[65]),14:(280,740,[106,272]),
 15:(280,740,[111,221,304,400,497]),16:(293,740,[166,387,580]),
 21:(288,740,[166,207,249,318,428,649]),22:(285,350,[318]),
 23:(280,490,[83,318,428]),24:(228,235,[180,207]),
 25:(251,340,[235]),26:(278,300,[207,235]),28:(280,740,[97,124,373,566,690]),
 30:(280,740,[711]),31:(275,740,[166,193,387,442,635]),
 34:(280,740,[262,456,649]),36:(255,740,[207,566]),
 38:(282,740,[207,249,337,558]),39:(280,380,[152,193,235,276,304]),
 41:(258,740,[618]),42:(258,680,[152,538]),46:(247,150,[83]),
 47:(260,740,[456,649]),48:(245,139,[83]),49:(208,510,[249,387,469]),
 50:(219,740,[663]),51:(222,244,[166]),
 53:(221,740,[414]),54:(221,636,[304,525]),55:(220,740,[359,469,704]),
 56:(219,129,[83]),57:(222,405,[276,290,318,345]),58:(226,340,[152]),
 59:(243,740,[193,400,607]),60:(242,740,[235,331,414,483]),
 61:(245,740,[111,207,262,318,469,676]),62:(251,740,[83,124,166,235,276,331,456,511,621,676]),
 63:(221,740,[56,97]),
}
# Additional bands interrupt the normal left / right flow.
EXTRA={
 22:[(281,740,[414,456,580,635])],24:[(255,740,[469])],
 46:[(248,740,[345,414])],51:[(223,740,[663,690])],56:[(240,420,[221]),(235,740,[649])],
 57:[(219,740,[428])],58:[(239,740,[456,621])],
}
# Use the row boundary of the *action* cell to preserve merged fault groups.
# Some continuations run over to the next page without repeating the fault.
TABLES={
 70:(306,[306,392,445,704]),71:(306,[45,63,494]),
 72:(279,[359,483,708]),73:(279,[45,132,529,598]),
 74:(288,[306,392,686,704]),75:(288,[45,494,581]),
 76:(279,[355,425,477,719]),77:(279,[45,218]),
 78:(253,[143,201,255,318,623]),79:(273,[75,156,192,262]),
 80:(243,[474,532,668]),81:(243,[45,174,506,589]),
 82:(261,[491,519,546,572,599,626,653,679,706]),
 83:(261,[45,72,98,125,152,179,205,232,259,286,314,342,369,395,422,449,476]),
 85:(351,[356,391,443,495,531,653,705]),86:(351,[45,132,533,585,603,672,707]),
 87:(351,[45,80,122,167,209,251,269,286,328,370,412,454,496,531,559,629,657,685,699,713]),
 88:(351,[45,59,74,129,171,213,255,297,311,325,354,382,423,465,535,632,715]),
 89:(351,[45,73,143,226,309,337,351,366,380,394,409,437,465,479,494,508,536,550,578,606]),
 90:(278,[128,143,312,326,341,355,369,384,398,412,426,441,555,583,611,626,640,654,669,683,701,715]),
 91:(278,[45,59,74,88,102,116,131,145,159,174,188,244,272,286,300,315,329,343,357,372,400,414,442,457,485,499,527,555,570,584,598,612,627,641,655,673,701,715]),
 92:(278,[45,73,115,171,226,254,282,311,325,353,367,395,423]),
 93:(293,[328,442,470,485,499,513,528,542,556,570,585,640]),
}
# Duplicated column headers, cover lettering and printed index entries are
# indexed but not repeated between paragraphs of a continuous topic.
INDEX={
 1:[(1,555)],4:[(0,740)],10:[(0,740)],11:[(0,145),(245,520),(545,570)],
 14:[(75,98)],15:[(80,100)],16:[(130,159)],20:[(660,689)],
 24:[(420,448)],26:[(140,180)],27:[(600,630)],30:[(595,620)],
 34:[(140,170)],36:[(105,128)],38:[(160,185)],40:[(0,740)],
 41:[(75,195)],45:[(415,440)],46:[(280,310)],47:[(325,350)],49:[(200,227)],
 50:[(615,640)],52:[(0,740)],53:[(0,300),(350,380)],54:[(80,100)],
 55:[(145,170)],56:[(175,198)],57:[(105,130)],58:[(105,130)],
 70:[(0,85),(290,306)],72:[(0,85),(326,359)],74:[(0,80),(290,306)],
 76:[(0,95),(340,354)],78:[(119,142)],79:[(52,74)],80:[(448,474)],82:[(464,491)],
 85:[(0,100),(338,356)],90:[(0,96),(111,128),(684,700)],91:[(656,672)],
 93:[(0,96),(300,328)],98:[(0,100)],
}
HEADS={
 3:[97],5:[83],11:[166,524],12:[645],13:[65,359],17:[152],18:[221],
 19:[235,304,359],20:[152,699],23:[497],24:[276,400],25:[400],
 26:[193,318,456],27:[207,639],29:[124,249],30:[207,629],32:[235,304],33:[406],
 34:[193],35:[152,387],37:[166,483],38:[83],43:[223,259,357,544,656],44:[151,274],
 46:[166,262],47:[83,221,359],48:[152],49:[152,525],50:[97],51:[290],
 53:[331],56:[525],57:[152,180,414],58:[359],64:[93,309,525],65:[56],
 66:[73,294,349,377,432,460],67:[139,304,429,525,580,691,705],
 68:[332,484],69:[277,387],77:[264,316],79:[272,375],80:[111],82:[56,296],
 94:[136,463],100:[336,707],101:[442],102:[108,120]
}

# These cells were emitted as one span across two printed columns.
SEAMS={(24,207):'Trouble shoot',(42,552):'c.i.',(49,497):'- Put HMCS-2',
       (57,345):'iv.Stop',(62,249):'Ensure LSB',(62,331):'i.Bring'}
GROUPS={(72,359):[359,377,395,412,430,448,466,483],
        (85,531):[531,566,600,653],(86,45):[45,97,132],
        (86,132):[132,184,237,289,341,376,428,481,533],
        (90,441):[441,455,469,484,498,512,527,541,555],
        (93,328):[328,342,356,371,385,399,414,428,442]}

def lines(p):
    items=[]
    for b in p.get_text('dict',flags=0)['blocks']:
        for line in b['lines']:
            text=''.join(sp['text'] for sp in line['spans']).strip()
            if not text:continue
            x,y=map(round,line['spans'][0]['origin'])
            seam=SEAMS.get((p.number+1,y))
            if seam and x<190:
                i=text.index(seam)
                items.extend([(y,x,text[:i]),(y,300,text[i:])])
            else:items.append((y,x,text))
    assert Counter(''.join(t for y,x,t in items if t).replace(' ',''))==Counter(''.join(p.get_text().split())),p.number+1
    footer=[t for y,x,t in items if y>=740]
    assert footer==[str(p.number+1)],(p.number+1,footer)
    return sorted(row for row in items if row[0]<740)

def clean(s):
    s=re.sub(r'\s+',' ',s.replace('\uf076','•')).strip()
    return re.sub(r'^(\d{1,2}|[a-zA-Z]|[ivxIVX]{2,4})\.(?=[A-Za-z])',r'\1. ',s)

def same_line(rows):
    groups=[]
    for y,x,s in rows:
        if not groups or y-groups[-1][0]>2:groups.append((y,[]))
        groups[-1][1].append((x,s))
    return [(y,clean(' '.join(s for x,s in sorted(row))))for y,row in groups]

point=re.compile(r'^(?:[•*]|[-–] |(?:\d{1,2}|[a-zA-Z]|[ivxIVX]{2,4})[.)](?!\d)|Note\b|If unsuccessful|Caution\b|When (?:relay|Q))')
def compose(doc,src):
    meta=json.loads((ROOT/'images.json').read_text())
    chapters=[]
    topics=[]
    for num,(title,hi,outline) in enumerate(CHAPTERS,1):
        chapter=dict(number=num,title=title,titleHi=hi,slices=[],to=CHAPTERS[num][2][0][0]-1 if num<len(CHAPTERS) else 104)
        chapter['from']=outline[0][0]
        chapters.append(chapter)
        for n,y,en,hindi in outline:
            t=dict(title=en,titleHi=hindi,page=n,depth=1,blocks=[],
                   keywords='WAG5 WAG-5 WAP4 WAP-4 WAM4 WAG7 WAP1 ELTC Uslapur Conventional TSD कन्वेंशनल')
            topics.append(((n,y),t))
            chapter['slices'].append(t)
    def blocks(n,y):
        return next(t['blocks'] for key,t in reversed(topics) if key<=(n,y))
    for n,p in enumerate(doc,1):
        remaining=lines(p)
        events=[]
        def take(a,b):
            found=[row for row in remaining if a<=row[0]<b]
            remaining[:]=[row for row in remaining if not a<=row[0]<b]
            return found
        def emit(y,s,role=None):
            s=clean(s)
            if not s or s=='.':return
            if (n,y)==(102,421):
                assert s=='4.'
                s='4. [Label missing in the original]'
            if (n,y)==(19,359):s=s.replace('8. 41 TWAC','8. TWAC')
            block=dict(page=n,type='text',text=s)
            if role:block['role']=role
            events.append((y,block))
        def index(rows):
            if rows:emit(rows[0][0],' '.join(t for y,x,t in rows),'chapter')
        def paragraphs(rows):
            last=-100
            for y,s in same_line(rows):
                if y in HEADS.get(n,[]):
                    emit(y,s,'heading')
                    last=-100
                elif y-last>24 or point.search(s) or not events or events[-1][1].get('role') or events[-1][1]['text'].endswith(('.','!','?')) or blocks(n,y) is not blocks(n,last):
                    emit(y,s)
                    last=y
                else:
                    events[-1][1]['text']+=' '+s
                    last=y
        for clip,lo,hi,label in FIGURES.get(n,[]):
            index(take(lo,hi+1))
            events.append((lo,dict(type='image',page=n,mediaId=meta['figures'][f'{n}-{lo}'],alt=label)))
        for a,b in INDEX.get(n,[]):index(take(a,b+1))
        for split,end,starts in ([PAIRS[n]] if n in PAIRS else [])+EXTRA.get(n,[]):
            for a,b in zip(starts,starts[1:]+[end]):
                row=take(a,b)
                assert row,(n,a)
                left=[r for r in row if r[1]<split]
                right=[r for r in row if r[1]>=split]
                label=' '.join(s for _,s in same_line(left))
                if (n,a)==(15,304):label=label.removesuffix(' or')
                if (n,a)==(15,497):label=label.rstrip(' .')
                emit(a,label,'heading')
                paragraphs(right)
        if n in TABLES:
            split,edges=TABLES[n]
            for a,b in zip(edges,edges[1:]):
                row=take(a,b)
                if not row:continue
                left=[r for r in row if r[1]<split]
                right=[r for r in row if r[1]>=split]
                # A centred serial number may be vertically halfway down
                # the message. Pull it out before joining wrapped lines.
                groups=GROUPS.get((n,a),[a,b])
                messages=[]
                for lo,hi in zip(groups,groups[1:]):
                    cell=[r for r in left if lo<=r[0]<hi]
                    number_col=125 if 85<=n<=89 else 88 if n>=90 else 89 if n==72 else 0
                    serial=[s for y,x,s in cell if x<number_col]
                    if number_col and cell:assert len(serial)==1 and serial[0].isdigit(),(n,a,serial)
                    message=clean(' '.join(s for _,s in same_line([r for r in cell if r[1]>=number_col])))
                    if message:messages.append((serial[0] if serial else '',message))
                name=messages[0][1] if messages else ''
                if len(messages)>1:
                    emit(a,'Display messages '+messages[0][0]+'–'+messages[-1][0],'heading')
                    for serial,message in messages:emit(a,serial+'. '+message)
                    emit(a,'Duties of loco pilot','subheading')
                elif messages and messages[0][0]:
                    emit(a,messages[0][0]+'. '+name,'heading')
                elif n==75 and a==45:
                    prev=next(t for t in reversed(blocks(n,a)) if t.get('role')=='heading')
                    prev['text']+=' '+name
                    index(left)
                elif name:emit(a,name,'heading')
                paragraphs(right)
        if n in [98,101,102]:
            for y,s in same_line(remaining):emit(y,s,'heading' if y in HEADS.get(n,[]) else None)
        else:paragraphs(remaining)
        for y,block in sorted(events,key=lambda e:e[0]):
            blocks(n,y).append(block)
    # Keep only one visible paragraph when a page change interrupts a sentence.
    for _,topic in topics:
        visible=[b for b in topic['blocks'] if b.get('role')!='chapter']
        for prev,b in zip(visible,visible[1:]):
            if prev['page']==b['page'] or b['page'] not in (21,22,35,44,56,60,63,69,71,73,75,77,84,92):continue
            assert 'text' in prev and 'text' in b
            prev['text']+=' '+b['text']
            b['role']='chapter'
        for prev,b in zip(visible,visible[1:]):
            if b.get('text')=='cm.' and prev.get('text','').endswith('sq.'):
                prev['text']+=' cm.'
                b['role']='chapter'
        for b in visible:
            if 'text' in b and b['page'] in (20,30,37,46,53):
                b['text']=re.sub(r'page (?:No\.?|number) (?:00|__)', '[page unspecified in source]', b['text'],flags=re.I)
    book=dict(title='WAG-5 / WAP-4 · Conventional TSD',sourceName=src.name,sourceHash=EDITION,
              format='topics',locale='en',pages=meta['pages'],chapters=chapters)
    for key,topic in topics:
        assert any(b.get('role')!='chapter' for b in topic['blocks']),key
    assert {b['page'] for _,t in topics for b in t['blocks']}==set(range(1,104))
    (ROOT/'book.json').write_text(json.dumps(book,ensure_ascii=False),encoding='utf8')
    print(len(chapters),'chapters',len(topics),'topics',sum(len(t['blocks']) for _,t in topics),'blocks')

if __name__=='__main__':
    src=Path(sys.argv[1])
    assert hashlib.sha256(src.read_bytes()).hexdigest()==EDITION
    doc=fitz.open(src)
    if '--render' in sys.argv:render(doc)
    compose(doc,src)
