#import "MRUI.h"
#import "MRWebSources.h"
UIColor *MRAccent(void){ return MRIsDark()?[UIColor colorWithRed:0.93 green:0.38 blue:0.40 alpha:1]:[UIColor colorWithRed:0.82 green:0.27 blue:0.30 alpha:1]; }
BOOL MRIsDark(void){ return [MRStore shared].theme>0; }
static UIColor *pick(CGFloat light,CGFloat gray,CGFloat black){ NSInteger t=[MRStore shared].theme; return [UIColor colorWithWhite:t==0?light:t==1?gray:black alpha:1]; }
UIColor *MRBg(void){ return pick(1,0.13,0); }
UIColor *MRGroupBg(void){ return MRIsDark()?pick(1,0.10,0):[UIColor groupTableViewBackgroundColor]; }
UIColor *MRCellBg(void){ return pick(1,0.16,0.08); }
UIColor *MRText(void){ return pick(0,0.93,0.90); }
UIColor *MRSub(void){ return pick(0.45,0.66,0.62); }
UIColor *MRFaint(void){ return pick(0.67,0.45,0.42); }
UIColor *MRSep(void){ return pick(0.80,0.26,0.18); }
UIColor *MRPress(void){ return pick(0.85,0.24,0.18); }
@implementation MRTableVC
- (void)viewDidLoad{ [super viewDidLoad]; BOOL g=self.tableView.style==UITableViewStyleGrouped; self.tableView.backgroundColor=g?MRGroupBg():MRBg(); self.tableView.separatorColor=MRSep(); self.tableView.indicatorStyle=MRIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault; }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; self.refreshControl.tintColor=MRSub(); }
- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)c forRowAtIndexPath:(NSIndexPath *)ip{
    c.backgroundColor=t.style==UITableViewStyleGrouped?MRCellBg():MRBg(); if(!MRIsDark()) return;
    if([c.textLabel.textColor isEqual:[UIColor blackColor]]) c.textLabel.textColor=MRText(); c.detailTextLabel.textColor=MRSub();
    if(c.selectionStyle!=UITableViewCellSelectionStyleNone&&c.selectedBackgroundView.tag!=77){ UIView *v=[UIView new]; v.tag=77; v.backgroundColor=MRPress(); c.selectedBackgroundView=v; }
}
- (void)hf:(UIView *)v bg:(BOOL)bg{ if(!MRIsDark()||![v isKindOfClass:[UITableViewHeaderFooterView class]]) return; UITableViewHeaderFooterView *h=(id)v; h.textLabel.textColor=MRSub(); if(bg&&self.tableView.style==UITableViewStylePlain) h.contentView.backgroundColor=MRCellBg(); }
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{ [self hf:v bg:YES]; }
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s{ [self hf:v bg:NO]; }
@end
void MRAlert(UIViewController *vc,NSString *t,NSString *m){ UIAlertController *a=[UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert]; [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]]; [vc presentViewController:a animated:YES completion:nil]; }
void MRSheet(UIViewController *vc,UIView *src,CGRect rect,NSString *title,NSArray *items){
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for(NSArray *i in items){ void(^b)(void)=i[1]; [a addAction:[UIAlertAction actionWithTitle:i[0] style:i.count>2?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ b(); }]]; }
    [a addAction:[UIAlertAction actionWithTitle:T(@"Cancel",@"Cancelar") style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView=src?:vc.view; a.popoverPresentationController.sourceRect=src?rect:CGRectMake(vc.view.bounds.size.width/2,80,1,1); [vc presentViewController:a animated:YES completion:nil];
}
void MRAskDelete(UIViewController *vc,NSDictionary *e,void(^after)(void)){
    UIAlertController *a=[UIAlertController alertControllerWithTitle:e[@"name"] message:[e[@"type"] isEqual:@"dir"]?T(@"Delete this folder and everything in it from the iPad? It can't be undone.",@"Apagar do iPad esta pasta e tudo o que há nela? Não é possível desfazer."):T(@"Delete this from the iPad? It can't be undone.",@"Apagar do iPad? Não é possível desfazer.") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:T(@"Cancel",@"Cancelar") style:UIAlertActionStyleCancel handler:^(UIAlertAction *x){ after(); }]];
    [a addAction:[UIAlertAction actionWithTitle:T(@"Delete",@"Apagar") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ NSError *er=nil; if([[NSFileManager defaultManager] removeItemAtPath:e[@"path"] error:&er]) [[MRStore shared] pathRemoved:e[@"path"]]; else MRAlert(vc,nil,er.localizedDescription); after(); }]]; [vc presentViewController:a animated:YES completion:nil];
}
UILabel *MREmptyLabel(NSString *t){ UILabel *l=[UILabel new]; l.numberOfLines=0; l.textAlignment=NSTextAlignmentCenter; l.textColor=MRSub(); l.font=[UIFont systemFontOfSize:18]; l.text=t; return l; }
NSString *MRSize(unsigned long long b){ return [NSByteCountFormatter stringFromByteCount:(long long)b countStyle:NSByteCountFormatterCountStyleFile]; }
NSArray *MRListLocal(NSString *path,NSInteger *images){
    NSFileManager *fm=[NSFileManager defaultManager]; NSMutableArray *dirs=[NSMutableArray array],*files=[NSMutableArray array],*pics=[NSMutableArray array];
    for(NSString *n in [fm contentsOfDirectoryAtPath:path error:NULL]){
        NSString *p=[path stringByAppendingPathComponent:n]; BOOL d=NO;
        if([n hasPrefix:@"."]){    // iCloud files that aren't on the iPad yet appear as ".name.cbz.icloud"
            if([n hasSuffix:@".icloud"]&&n.length>8){ NSString *real=[n substringWithRange:NSMakeRange(1,n.length-8)]; if(MRIsBookName(real)) [files addObject:@{@"name":real,@"path":[path stringByAppendingPathComponent:real],@"type":@"cloud",@"size":@0}]; }
            continue;
        }
        if(![fm fileExistsAtPath:p isDirectory:&d]) continue;
        if(d) [dirs addObject:@{@"name":n,@"path":p,@"type":@"dir",@"size":@0}];
        else if(MRIsBookName(n)) [files addObject:@{@"name":n,@"path":p,@"type":@"cbz",@"size":@([[fm attributesOfItemAtPath:p error:NULL] fileSize])}];
        else if(MRIsImageName(n)) [pics addObject:@{@"name":n,@"path":p,@"type":@"image",@"size":@0}];
    }
    NSComparator c=^NSComparisonResult(NSDictionary *a,NSDictionary *b){ return [a[@"name"] localizedStandardCompare:b[@"name"]]; };
    [dirs sortUsingComparator:c]; [files sortUsingComparator:c]; [pics sortUsingComparator:c]; if(images) *images=(NSInteger)pics.count; return [[dirs arrayByAddingObjectsFromArray:files] arrayByAddingObjectsFromArray:pics];
}
static NSInteger indexOfKey(NSArray *a,NSString *k){ for(NSUInteger i=0;i<a.count;i++) if([[a[i] key] isEqualToString:k]) return (NSInteger)i; return NSNotFound; }
void MROpenChapter(MRChapter *c,UIViewController *from){
    if([c.kind isEqualToString:@"md"]){
        NSString *sk=[@"md:" stringByAppendingString:c.mangaId?:@""]; NSDictionary *item=[[MRStore shared] itemForKey:sk]; MRManga *m=[MRManga fromDict:item[@"manga"]];
        void(^go)(NSArray *)=^(NSArray *l){ NSInteger i=indexOfKey(l,c.key); if(i==NSNotFound){ l=@[c]; i=0; } [MRReaderVC open:l at:i series:sk title:m.title longStrip:m.longStrip from:from]; };
        NSArray *cached=[[MRStore shared] cachedChapters:c.mangaId]; if(indexOfKey(cached,c.key)!=NSNotFound||MRIsDownloaded(c.ident)){ go(cached); return; }
        [MRMangaDex chaptersOf:c.mangaId langs:[MRStore shared].chapterLangs done:^(NSArray *l,NSError *e){ if(l&&item) [[MRStore shared] cacheChapters:l forManga:c.mangaId]; go(l); }]; return;
    }
    NSString *dir=c.ident.stringByDeletingLastPathComponent;
    void(^go)(NSArray *)=^(NSArray *entries){
        NSMutableArray *l=[NSMutableArray array]; for(id o in entries){ NSDictionary *e=MRObj(o,[NSDictionary class]); if(![e[@"type"] isEqual:@"cbz"]) continue; MRChapter *x=[MRChapter new]; x.kind=c.kind; x.ident=e[@"path"]; x.title=[e[@"name"] stringByDeletingPathExtension]; [l addObject:x]; }
        NSInteger i=indexOfKey(l,c.key); if(i==NSNotFound){ [l setArray:@[c]]; i=0; } [MRReaderVC open:l at:i series:[@"dir:" stringByAppendingString:dir] title:dir.lastPathComponent longStrip:NO from:from];
    };
    if([c.kind isEqualToString:@"dir"]){ [MRReaderVC open:@[c] at:0 series:c.key title:nil longStrip:NO from:from]; return; }
    go(MRListLocal(dir,NULL));
}
@implementation MRGridCell
- (instancetype)initWithFrame:(CGRect)f{
    if((self=[super initWithFrame:f])){
        _cover=[[MRCoverView alloc] initWithFrame:CGRectZero]; [self.contentView addSubview:_cover];
        _title=[UILabel new]; _title.font=[UIFont boldSystemFontOfSize:13]; _title.numberOfLines=2; _title.textColor=MRText(); [self.contentView addSubview:_title];
        _sub=[UILabel new]; _sub.font=[UIFont systemFontOfSize:12]; _sub.textColor=MRSub(); [self.contentView addSubview:_sub];
        _badge=[UILabel new]; _badge.font=[UIFont boldSystemFontOfSize:13]; _badge.textColor=[UIColor whiteColor]; _badge.backgroundColor=MRAccent(); _badge.textAlignment=NSTextAlignmentCenter; _badge.layer.cornerRadius=11; _badge.clipsToBounds=YES; [self.contentView addSubview:_badge];
    } return self;
}
- (void)layoutSubviews{ [super layoutSubviews]; CGFloat w=self.contentView.bounds.size.width,h=round(w*1.45); _cover.frame=CGRectMake(0,0,w,h); CGSize s=[_title sizeThatFits:CGSizeMake(w,40)]; _title.frame=CGRectMake(0,h+5,w,MIN(ceil(s.height),36)); _sub.frame=CGRectMake(0,CGRectGetMaxY(_title.frame)+1,w,16); CGFloat bw=MAX(22,[_badge sizeThatFits:CGSizeZero].width+12); _badge.frame=CGRectMake(w-bw-5,5,bw,22); }
- (void)setHighlighted:(BOOL)h{ [super setHighlighted:h]; self.contentView.alpha=h?0.5:1; }
@end
UICollectionViewFlowLayout *MRGridLayout(void){ UICollectionViewFlowLayout *l=[UICollectionViewFlowLayout new]; l.sectionInset=UIEdgeInsetsMake(16,16,16,16); l.minimumInteritemSpacing=14; l.minimumLineSpacing=14; l.itemSize=CGSizeMake(135,254); return l; }
void MRFitGrid(UICollectionView *cv){
    UICollectionViewFlowLayout *l=(id)cv.collectionViewLayout; CGFloat W=cv.bounds.size.width-32; if(W<100) return; NSInteger n=MAX(2,(NSInteger)floor((W+14)/(140+14))); CGFloat w=floor((W-14*(n-1))/n); CGSize s=CGSizeMake(w,round(w*1.45)+60);
    if(!CGSizeEqualToSize(s,l.itemSize)){ l.itemSize=s; [l invalidateLayout]; }
}
// ================================================================== Library
// One entry per item in the Manga folder: folders, books, and the loose images together.
NSArray *MRFolderItems(NSString *root){
    NSFileManager *fm=[NSFileManager defaultManager]; NSMutableArray *o=[NSMutableArray array]; NSInteger pics=0; double picDate=0; NSString *firstPic=nil;
    for(NSDictionary *e in MRListLocal(root,NULL)){
        double t=[[fm attributesOfItemAtPath:e[@"path"] error:NULL][NSFileModificationDate] timeIntervalSince1970];
        if([e[@"type"] isEqual:@"image"]){ pics++; picDate=MAX(picDate,t); if(!firstPic) firstPic=e[@"path"]; continue; }
        NSMutableDictionary *m=[e mutableCopy]; m[@"date"]=@(t);
        if([e[@"type"] isEqual:@"dir"]){ NSInteger im=0,n=0; for(NSDictionary *x in MRListLocal(e[@"path"],&im)) if(![x[@"type"] isEqual:@"image"]) n++; m[@"books"]=@(n); m[@"images"]=@(im); }
        [o addObject:m];
    }
    if(pics) [o addObject:@{@"type":@"images",@"path":root,@"cover":firstPic,@"images":@(pics),@"date":@(picDate)}]; return o;
}
static NSString *imagesText(NSInteger n){ return [NSString stringWithFormat:n==1?T(@"%ld image",@"%ld imagem"):T(@"%ld images",@"%ld imagens"),(long)n]; }
void MRFillFileCell(MRGridCell *c,NSDictionary *i){
        NSString *ty=i[@"type"],*p=i[@"path"]; c.badge.hidden=YES;
        if([ty isEqual:@"images"]){ c.title.text=T(@"Loose images",@"Imagens soltas"); c.sub.text=imagesText([i[@"images"] integerValue]); [c.cover setLocalPath:i[@"cover"]]; }
        else if([ty isEqual:@"dir"]){ NSInteger b=[i[@"books"] integerValue],m=[i[@"images"] integerValue]; NSString *last=[[MRStore shared] seen:[@"dir:" stringByAppendingString:p]][@"title"]; c.title.text=i[@"name"]; c.sub.text=b&&last.length?last:b?[NSString stringWithFormat:b==1?T(@"%ld item",@"%ld item"):T(@"%ld items",@"%ld itens"),(long)b]:m?imagesText(m):T(@"Empty folder",@"Pasta vazia"); [c.cover setLocalPath:p]; }
        else { NSDictionary *g=[[MRStore shared] progressFor:[@"file:" stringByAppendingString:p]]; NSString *kind=MRIsPDFName(p)?@"PDF":[p.pathExtension uppercaseString]; c.title.text=[i[@"name"] stringByDeletingPathExtension]; c.sub.text=[g[@"r"] boolValue]?[kind stringByAppendingString:T(@" · read",@" · lido")]:[g[@"c"] integerValue]?[NSString stringWithFormat:@"%@ · %ld/%ld",kind,[g[@"p"] longValue]+1,[g[@"c"] longValue]]:kind; [c.cover setLocalPath:p]; }
        [c setNeedsLayout];
}
@interface MRHeadView : UICollectionReusableView
@property(nonatomic,strong) UILabel *label;
@end
@implementation MRHeadView
- (instancetype)initWithFrame:(CGRect)f{ if((self=[super initWithFrame:f])){ _label=[UILabel new]; _label.font=[UIFont boldSystemFontOfSize:20]; _label.textColor=MRText(); [self addSubview:_label]; } return self; }
- (void)layoutSubviews{ [super layoutSubviews]; _label.frame=CGRectMake(16,12,self.bounds.size.width-32,26); }
@end
@implementation MRLibraryVC{ NSArray *_items,*_files; NSInteger _scan; UIBarButtonItem *_groupB; }
- (instancetype)init{ return [super initWithCollectionViewLayout:MRGridLayout()]; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.title=T(@"Library",@"Biblioteca"); self.collectionView.backgroundColor=MRBg(); self.collectionView.indicatorStyle=MRIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault; self.collectionView.alwaysBounceVertical=YES; [self.collectionView registerClass:[MRGridCell class] forCellWithReuseIdentifier:@"c"]; [self.collectionView registerClass:[MRHeadView class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"h"];
    _groupB=[[UIBarButtonItem alloc] initWithTitle:T(@"Group files",@"Agrupar arquivos") style:UIBarButtonItemStylePlain target:self action:@selector(group)];
    self.navigationItem.rightBarButtonItems=@[[[UIBarButtonItem alloc] initWithTitle:T(@"Downloads",@"Downloads") style:UIBarButtonItemStylePlain target:self action:@selector(downloads)],_groupB];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:T(@"Continue reading",@"Continuar lendo") style:UIBarButtonItemStylePlain target:self action:@selector(resume)];
    [self.collectionView addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(hold:)]];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:MRStoreChanged object:nil];
}
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewDidLayoutSubviews{ [super viewDidLayoutSubviews]; MRFitGrid(self.collectionView); }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; [self reload]; }
- (void)reload{ [self draw]; [self scan]; }
- (void)scan{      // looks at the folder in the background; only the newest look counts
    NSInteger n=++_scan; __weak MRLibraryVC *w=self;
    dispatch_async(dispatch_get_global_queue(0,0),^{ NSArray *f=MRFolderItems(MRMangaDir()); dispatch_async(dispatch_get_main_queue(),^{ MRLibraryVC *s=w; if(!s||s->_scan!=n) return;
        MRStore *st=[MRStore shared]; double(^when)(NSDictionary *)=^double(NSDictionary *i){ NSString *p=i[@"path"]; double r=[i[@"type"] isEqual:@"cbz"]?[[st progressFor:[@"file:" stringByAppendingString:p]][@"t"] doubleValue]:[i[@"type"] isEqual:@"images"]?[[st progressFor:[@"dir:" stringByAppendingString:p]][@"t"] doubleValue]:[[st seen:[@"dir:" stringByAppendingString:p]][@"t"] doubleValue]; return MAX(r,[i[@"date"] doubleValue]); };
        NSArray *sorted=[f sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){ double x=when(a),y=when(b); return x>y?NSOrderedAscending:x<y?NSOrderedDescending:NSOrderedSame; }];
        s->_files=sorted; [s draw]; }); });
}
- (void)draw{
    NSMutableArray *l=[NSMutableArray array]; NSString *root=MRMangaDir(); for(NSDictionary *i in [MRStore shared].library) if(![[i[@"path"] stringByDeletingLastPathComponent] isEqualToString:root]) [l addObject:i];   // folders in Manga already show under Imported files
    _items=[l sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){ double x=MAX([a[@"readAt"] doubleValue],[a[@"addedAt"] doubleValue]),y=MAX([b[@"readAt"] doubleValue],[b[@"addedAt"] doubleValue]); return x>y?NSOrderedAscending:x<y?NSOrderedDescending:NSOrderedSame; }];
    self.collectionView.backgroundView=_items.count||_files.count||!_files?nil:MREmptyLabel(T(@"Your library is empty.\n\nFind a series in the MangaDex tab and tap “Add to Library”,\nor bring in your own files with Files › Send files from your PC.",@"Sua biblioteca está vazia.\n\nEncontre uma série na aba MangaDex e toque em “Adicionar à biblioteca”,\nou traga seus arquivos em Arquivos › Enviar arquivos do PC."));
    self.navigationItem.leftBarButtonItem.enabled=[MRStore shared].recents.count>0; BOOL any=NO; for(NSDictionary *i in _files) if(![i[@"type"] isEqual:@"dir"]) any=YES; _groupB.enabled=any; [self.collectionView reloadData];
}
- (void)group{
    NSMutableArray *files=[NSMutableArray array],*dirs=[NSMutableArray array]; for(NSDictionary *i in _files){ if([i[@"type"] isEqual:@"cbz"]) [files addObject:i[@"name"]]; else if([i[@"type"] isEqual:@"dir"]) [dirs addObject:i[@"name"]]; }
    [files sortUsingSelector:@selector(localizedStandardCompare:)]; NSArray *g=MRSuggestGroups(files,dirs); UIView *bar=self.navigationController.navigationBar; CGRect at=CGRectMake(bar.bounds.size.width-190,bar.bounds.size.height-6,1,1);
    MRSheet(self,bar,at,nil,@[@[T(@"Choose files…",@"Escolher arquivos…"),^{ [self.navigationController pushViewController:[[MRPickVC alloc] initWithGroup:nil] animated:YES]; }],@[T(@"Group by name…",@"Agrupar pelo nome…"),^{ dispatch_async(dispatch_get_main_queue(),^{ [self confirm:g]; }); }]]);
}
- (void)confirm:(NSArray *)g{
    if(!g.count){ MRAlert(self,T(@"No series found",@"Nenhuma série encontrada"),T(@"No two files have names that look like the same series. Use “Choose files…” to group them yourself.",@"Não há dois arquivos com nomes que pareçam da mesma série. Use “Escolher arquivos…” para agrupar por conta própria.")); return; }
    NSMutableArray *l=[NSMutableArray array]; for(NSDictionary *x in g){ if(l.count==12){ [l addObject:[NSString stringWithFormat:T(@"and %ld more",@"e mais %ld"),(long)g.count-12]]; break; } [l addObject:[NSString stringWithFormat:@"%@ (%ld)",x[@"name"],(long)[x[@"files"] count]]]; }
    UIAlertController *a=[UIAlertController alertControllerWithTitle:T(@"Create these groups?",@"Criar estes grupos?") message:[l componentsJoinedByString:@"\n"] preferredStyle:UIAlertControllerStyleAlert]; [a addAction:[UIAlertAction actionWithTitle:T(@"Cancel",@"Cancelar") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:T(@"Group",@"Agrupar") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ NSError *e=nil; NSString *root=MRMangaDir(); for(NSDictionary *y in g){ NSMutableArray *p=[NSMutableArray array]; for(NSString *f in y[@"files"]) [p addObject:[root stringByAppendingPathComponent:f]]; MRMoveInto(p,[root stringByAppendingPathComponent:MRSafeName(y[@"name"])],&e); } if(e) MRAlert(self,T(@"Some files couldn't be moved",@"Alguns arquivos não puderam ser movidos"),e.localizedDescription); }]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)downloads{ [self.navigationController pushViewController:[[MRDownloadsVC alloc] initWithStyle:UITableViewStyleGrouped] animated:YES]; }
- (void)resume{ MRChapter *c=[MRChapter fromDict:[MRStore shared].recents.firstObject]; if(c) MROpenChapter(c,self); }
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)c{ return 2; }
- (NSInteger)collectionView:(UICollectionView *)c numberOfItemsInSection:(NSInteger)s{ return (NSInteger)(s?_files:_items).count; }
- (CGSize)collectionView:(UICollectionView *)c layout:(UICollectionViewLayout *)l referenceSizeForHeaderInSection:(NSInteger)s{ return CGSizeMake(c.bounds.size.width,(s?_files:_items).count?40:0); }
- (UIEdgeInsets)collectionView:(UICollectionView *)c layout:(UICollectionViewLayout *)l insetForSectionAtIndex:(NSInteger)s{ return (s?_files:_items).count?UIEdgeInsetsMake(12,16,16,16):UIEdgeInsetsZero; }
- (UICollectionReusableView *)collectionView:(UICollectionView *)c viewForSupplementaryElementOfKind:(NSString *)k atIndexPath:(NSIndexPath *)ip{ MRHeadView *h=[c dequeueReusableSupplementaryViewOfKind:k withReuseIdentifier:@"h" forIndexPath:ip]; h.label.text=ip.section?T(@"Imported files",@"Arquivos importados"):T(@"Series",@"Séries"); return h; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip{
    MRGridCell *c=[cv dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:ip]; NSDictionary *i=ip.section?_files[ip.item]:_items[ip.item];
    if(ip.section){
        MRFillFileCell(c,i); return c;
    }
    NSString *k=i[@"kind"]; c.title.text=i[@"title"]; NSInteger f=[i[@"fresh"] integerValue]; c.badge.text=[NSString stringWithFormat:@"%ld",(long)f]; c.badge.hidden=f<=0; c.sub.text=i[@"lastTitle"]?:([k isEqual:@"md"]?@"MangaDex":T(@"Files",@"Arquivos"));
    if([k isEqual:@"md"]) [c.cover setURL:[[MRManga fromDict:i[@"manga"]] coverURL:256] keep:YES]; else [c.cover setLocalPath:i[@"path"]]; [c setNeedsLayout]; return c;
}
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip{
    NSDictionary *i=ip.section?_files[ip.item]:_items[ip.item]; UIViewController *v;
    if(ip.section){
        NSString *p=i[@"path"]; if([i[@"type"] isEqual:@"cbz"]){ MRChapter *c=[MRChapter new]; c.kind=@"file"; c.ident=p; c.title=[i[@"name"] stringByDeletingPathExtension]; [MRReaderVC open:@[c] at:0 series:c.key title:nil longStrip:NO from:self]; return; }
        if([i[@"type"] isEqual:@"images"]||([i[@"books"] integerValue]==0&&[i[@"images"] integerValue]>0)){ MRChapter *c=[MRChapter new]; c.kind=@"dir"; c.ident=p; c.title=[i[@"type"] isEqual:@"images"]?T(@"Loose images",@"Imagens soltas"):i[@"name"]; [MRReaderVC open:@[c] at:0 series:c.key title:nil longStrip:NO from:self]; return; }
        v=[[MRGroupVC alloc] initWithPath:p];
    }else if([i[@"kind"] isEqual:@"md"]){ MRManga *m=[MRManga fromDict:i[@"manga"]]; if(!m) return; v=[[MRDetailVC alloc] initWithManga:m]; }
    else v=[[MRBrowserVC alloc] initWithKind:[i[@"path"] hasPrefix:MRICloudDir()]?@"icloud":@"local" path:i[@"path"] title:i[@"title"]];
    [self.navigationController pushViewController:v animated:YES];
}
- (void)hold:(UILongPressGestureRecognizer *)g{
    if(g.state!=UIGestureRecognizerStateBegan) return; NSIndexPath *ip=[self.collectionView indexPathForItemAtPoint:[g locationInView:self.collectionView]]; if(!ip) return; NSDictionary *i=ip.section?_files[ip.item]:_items[ip.item]; UIView *c=[self.collectionView cellForItemAtIndexPath:ip];
    if(!ip.section){ MRSheet(self,c,c.bounds,i[@"title"],@[@[T(@"Remove from Library",@"Remover da biblioteca"),^{ [[MRStore shared] removeItem:i[@"key"]]; },@YES]]); return; }
    if([i[@"type"] isEqual:@"images"]){ MRSheet(self,c,c.bounds,nil,@[@[T(@"Show each image",@"Mostrar cada imagem"),^{ [self.navigationController pushViewController:[[MRBrowserVC alloc] initWithKind:@"local" path:MRMangaDir() title:T(@"On this iPad",@"Neste iPad")] animated:YES]; }]]); return; }
    NSMutableArray *o=[NSMutableArray array]; NSString *p=i[@"path"];
    if([i[@"type"] isEqual:@"dir"]){ [o addObject:@[T(@"Show group",@"Mostrar grupo"),^{ [self.navigationController pushViewController:[[MRGroupVC alloc] initWithPath:p] animated:YES]; }]]; [o addObject:@[T(@"Rename…",@"Renomear…"),^{ MRAskRenameGroup(self,p,nil); }]]; if([i[@"books"] integerValue]) [o addObject:@[T(@"Ungroup…",@"Desagrupar…"),^{ MRAskUngroup(self,p,nil); }]]; }
    else [o addObject:@[T(@"Add to group…",@"Adicionar a um grupo…"),^{ dispatch_async(dispatch_get_main_queue(),^{ MRAskGroup(self,@[p],nil); }); }]];
    [o addObject:@[T(@"Delete from iPad…",@"Apagar do iPad…"),^{ dispatch_async(dispatch_get_main_queue(),^{ MRAskDelete(self,i,^{ [self reload]; }); }); },@YES]]; MRSheet(self,c,c.bounds,i[@"name"],o);
}
@end
// ================================================================== Unified manga search
@interface MRSearchVC()<UISearchBarDelegate>
- (void)cancelSearchRequests;
- (void)combinedSearchPartFinished:(NSInteger)generation;
- (void)rebuildCombinedResults;
@end
@implementation MRSearchVC {
    NSMutableArray *_r;
    NSInteger _off, _total, _gen, _pendingSources;
    BOOL _busy;
    UISearchBar *_sb;
    UISegmentedControl *_seg;
    NSArray *_langsUsed;
    NSString *_activeQuery;
    NSMutableArray *_searchRequests;
    NSArray *_combinedMD;
    NSInteger _combinedTotal;
    NSMutableDictionary *_combinedSources, *_sourceErrors;
    NSMutableSet *_finishedSources;
    NSError *_mangaDexSearchError;
}
- (instancetype)init{ return [super initWithCollectionViewLayout:MRGridLayout()]; }
- (void)viewDidLoad{
    [super viewDidLoad];
    self.title=@"MangaDex";
    _r=[NSMutableArray array];
    _searchRequests=[NSMutableArray array];
    self.collectionView.backgroundColor=MRBg();
    self.collectionView.indicatorStyle=MRIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault;
    self.collectionView.alwaysBounceVertical=YES;
    self.collectionView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    [self.collectionView registerClass:[MRGridCell class] forCellWithReuseIdentifier:@"c"];
    _sb=[[UISearchBar alloc] initWithFrame:CGRectMake(0,0,360,44)];
    _sb.placeholder=T(@"Search all manga sources",@"Buscar em todas as fontes");
    _sb.delegate=self;
    if(MRIsDark()){
        _sb.searchBarStyle=UISearchBarStyleMinimal;
        _sb.keyboardAppearance=UIKeyboardAppearanceDark;
        for(UIView *a in _sb.subviews) for(UIView *f in [a.subviews arrayByAddingObject:a])
            if([f isKindOfClass:[UITextField class]]) [(UITextField *)f setTextColor:MRText()];
    }
    self.navigationItem.titleView=_sb;
    _seg=[[UISegmentedControl alloc] initWithItems:@[T(@"Popular",@"Populares"),T(@"Latest",@"Recentes")]];
    _seg.selectedSegmentIndex=0;
    [_seg addTarget:self action:@selector(fresh) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithCustomView:_seg];
    UIBarButtonItem *languages=[[UIBarButtonItem alloc] initWithTitle:T(@"Languages",@"Idiomas") style:UIBarButtonItemStylePlain target:self action:@selector(langs)];
    UIBarButtonItem *sources=[[UIBarButtonItem alloc] initWithTitle:T(@"Browse",@"Fontes") style:UIBarButtonItemStylePlain target:self action:@selector(sources)];
    self.navigationItem.rightBarButtonItems=@[languages,sources];
}
- (void)dealloc{ [self cancelSearchRequests]; }
- (void)viewDidLayoutSubviews{ [super viewDidLayoutSubviews]; MRFitGrid(self.collectionView); }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; if(![_langsUsed isEqual:[MRStore shared].chapterLangs]) [self fresh]; }
- (void)langs{ [self.navigationController pushViewController:[[MRLangsVC alloc] initWithStyle:UITableViewStyleGrouped] animated:YES]; }
- (void)sources{ [self.navigationController pushViewController:[MRSourceSearchVC new] animated:YES]; }
- (void)cancelSearchRequests{
    for(MRRequest *request in _searchRequests) [request cancel];
    [_searchRequests removeAllObjects];
}
- (MRWebManga *)shortcutForSource:(NSString *)sourceID title:(NSString *)title url:(NSString *)url subtitle:(NSString *)subtitle{
    MRWebManga *m=[MRWebManga new];
    m.sourceID=sourceID;
    m.sourceName=MRWebSourceName(sourceID);
    m.title=title;
    m.url=url;
    m.subtitle=subtitle;
    m.shortcut=YES;
    return m;
}
- (void)fresh{
    _gen++;
    [self cancelSearchRequests];
    _busy=NO;
    _off=_total=0;
    [_r removeAllObjects];
    _langsUsed=[MRStore shared].chapterLangs;
    _activeQuery=[[_sb.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] copy];
    self.navigationItem.leftBarButtonItem.enabled=!_activeQuery.length;
    [self.collectionView reloadData];
    if(_activeQuery.length){
        [self searchEverywhere:_activeQuery generation:_gen];
    }else{
        [self more];
    }
}
- (void)searchEverywhere:(NSString *)query generation:(NSInteger)generation{
    NSArray *sourceIDs=MRWebSourceIDs();
    _busy=YES;
    _pendingSources=(NSInteger)sourceIDs.count+1;
    _combinedMD=@[];
    _combinedTotal=0;
    _combinedSources=[NSMutableDictionary dictionary];
    _sourceErrors=[NSMutableDictionary dictionary];
    _finishedSources=[NSMutableSet set];
    _mangaDexSearchError=nil;
    self.collectionView.backgroundView=MREmptyLabel(T(@"Searching MangaDex and other sources…",@"Buscando no MangaDex e em outras fontes…"));
    [self.collectionView reloadData];

    __weak MRSearchVC *weakSelf=self;
    MRRequest *md=[MRMangaDex search:query order:@"relevance" offset:0 done:^(NSArray *m,NSInteger total,NSError *error){
        MRSearchVC *s=weakSelf;
        if(!s||s->_gen!=generation) return;
        s->_combinedMD=m?:@[];
        s->_combinedTotal=total;
        s->_mangaDexSearchError=error;
        [s combinedSearchPartFinished:generation];
        [s rebuildCombinedResults];
    }];
    if(md) [_searchRequests addObject:md];

    for(NSString *sourceID in sourceIDs){
        MRRequest *request=MRWebSourceSearch(sourceID,query,^(NSArray *results,NSError *error){
            MRSearchVC *s=weakSelf;
            if(!s||s->_gen!=generation) return;
            s->_combinedSources[sourceID]=results?:@[];
            if(error) s->_sourceErrors[sourceID]=error.localizedDescription?:@"Unavailable";
            [s->_finishedSources addObject:sourceID];
            [s combinedSearchPartFinished:generation];
            [s rebuildCombinedResults];
        });
        if(request) [_searchRequests addObject:request];
    }
}
- (void)combinedSearchPartFinished:(NSInteger)generation{
    if(_gen!=generation||_pendingSources<=0) return;
    _pendingSources--;
    if(!_pendingSources){
        _busy=NO;
        _off=30;
        _total=_combinedTotal;
    }
}
- (void)rebuildCombinedResults{
    [_r removeAllObjects];
    [_r addObjectsFromArray:_combinedMD?:@[]];
    for(NSString *sourceID in MRWebSourceIDs()){
        if(![_finishedSources containsObject:sourceID]) continue;
        NSArray *found=_combinedSources[sourceID]?:@[];
        [_r addObjectsFromArray:found];
        if(!found.count){
            NSString *url=MRWebSourceSearchURL(sourceID,_activeQuery);
            NSString *label=[NSString stringWithFormat:T(@"Open %@ search in browser",@"Abrir busca de %@ no navegador"),MRWebSourceName(sourceID)];
            NSString *note=_sourceErrors[sourceID]?:T(@"No results could be read from this page",@"Não foi possível ler os resultados desta página");
            [_r addObject:[self shortcutForSource:sourceID title:label url:url subtitle:note]];
        }
    }
    if(_r.count){
        self.collectionView.backgroundView=nil;
    }else if(_pendingSources){
        self.collectionView.backgroundView=MREmptyLabel(T(@"Searching MangaDex and other sources…",@"Buscando no MangaDex e em outras fontes…"));
    }else{
        NSString *message=_mangaDexSearchError.localizedDescription?:T(@"No results found.",@"Nenhum resultado encontrado.");
        self.collectionView.backgroundView=MREmptyLabel(message);
    }
    [self.collectionView reloadData];
}
- (void)more{
    if(_busy||(_off>0&&_off>=_total)) return;
    _busy=YES;
    NSInteger generation=_gen;
    __weak MRSearchVC *weakSelf=self;
    if(!_r.count) self.collectionView.backgroundView=MREmptyLabel(T(@"Loading…",@"Carregando…"));
    NSString *query=_activeQuery?:@"";
    NSString *order=query.length?@"relevance":(_seg.selectedSegmentIndex==1?@"latestUploadedChapter":@"followedCount");
    MRRequest *request=[MRMangaDex search:query order:order offset:_off done:^(NSArray *m,NSInteger total,NSError *error){
        MRSearchVC *s=weakSelf;
        if(!s||s->_gen!=generation) return;
        s->_busy=NO;
        if(error){
            if(!s->_r.count) s.collectionView.backgroundView=MREmptyLabel([error.localizedDescription stringByAppendingString:T(@"\n\nPull down to try again.",@"\n\nPuxe para tentar novamente.")]);
            s->_langsUsed=nil;
            return;
        }
        s->_off+=30;
        s->_total=total;
        [s->_r addObjectsFromArray:m];
        s.collectionView.backgroundView=s->_r.count?nil:MREmptyLabel(T(@"Nothing found in your languages.",@"Nada encontrado nos seus idiomas."));
        [s.collectionView reloadData];
    }];
    if(request) [_searchRequests addObject:request];
}
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d{
    if(s.contentOffset.y+s.contentInset.top<-70&&!_busy) [self fresh];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar{ [bar resignFirstResponder]; [self fresh]; }
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text{ if(!text.length) [self fresh]; }
- (NSInteger)collectionView:(UICollectionView *)c numberOfItemsInSection:(NSInteger)section{ return (NSInteger)_r.count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip{
    MRGridCell *cell=[cv dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:ip];
    id result=_r[ip.item];
    if([result isKindOfClass:[MRManga class]]){
        MRManga *m=result;
        cell.title.text=m.title;
        cell.sub.text=m.author.length?[NSString stringWithFormat:@"MangaDex · %@",m.author]:@"MangaDex";
        cell.badge.text=@"✓";
        cell.badge.hidden=[[MRStore shared] itemForKey:[@"md:" stringByAppendingString:m.ident]]==nil;
        [cell.cover setURL:[m coverURL:256] keep:NO];
    }else{
        MRWebManga *m=result;
        cell.title.text=m.title;
        cell.sub.text=m.shortcut?[NSString stringWithFormat:@"%@ · %@",m.sourceName,m.subtitle?:@""]:m.sourceName;
        NSDictionary *codes=@{@"mf":@"MF",@"mg":@"MG",@"mh":@"MH",@"ds":@"DS"};
        cell.badge.text=m.shortcut?@"WEB":(codes[m.sourceID]?:@"WEB");
        cell.badge.hidden=NO;
        [cell.cover setURL:m.coverURL keep:NO];
    }
    [cell setNeedsLayout];
    if(ip.item>=(NSInteger)_r.count-8) dispatch_async(dispatch_get_main_queue(),^{ [self more]; });
    return cell;
}
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip{
    [_sb resignFirstResponder];
    id result=_r[ip.item];
    if([result isKindOfClass:[MRManga class]]){
        [self.navigationController pushViewController:[[MRDetailVC alloc] initWithManga:result] animated:YES];
    }else{
        MRWebManga *m=result;
        MROpenSourceURL(m.url,m.sourceName,self);
    }
}
@end
// ================================================================== series page
@implementation MRDetailVC{ MRManga *_m; NSString *_key; NSArray *_all,*_shown,*_langs; NSString *_lang; BOOL _asc,_busy,_open; UIView *_head; MRCoverView *_cover; UILabel *_t,*_sub,*_desc; UIButton *_add,*_read,*_dl; UISegmentedControl *_seg; UILabel *_foot; NSString *_err; NSArray *_langsUsed; }
- (instancetype)initWithManga:(MRManga *)m{ if((self=[super initWithStyle:UITableViewStylePlain])){ _m=m; _key=[@"md:" stringByAppendingString:m.ident]; self.hidesBottomBarWhenPushed=NO; } return self; }
- (UIButton *)btn:(SEL)s{ UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem]; b.titleLabel.font=[UIFont boldSystemFontOfSize:16]; b.layer.cornerRadius=6; b.layer.borderWidth=1; b.layer.borderColor=MRAccent().CGColor; [b addTarget:self action:s forControlEvents:UIControlEventTouchUpInside]; [_head addSubview:b]; return b; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.title=_m.title; _head=[UIView new]; _cover=[[MRCoverView alloc] initWithFrame:CGRectZero]; [_head addSubview:_cover]; [_cover setURL:[_m coverURL:256] keep:[self item]!=nil];
    _t=[UILabel new]; _t.font=[UIFont boldSystemFontOfSize:22]; _t.numberOfLines=2; _t.text=_m.title; _t.textColor=MRText(); [_head addSubview:_t]; _sub=[UILabel new]; _sub.font=[UIFont systemFontOfSize:15]; _sub.textColor=MRSub(); [_head addSubview:_sub];
    NSDictionary *st=@{@"ongoing":T(@"Ongoing",@"Em andamento"),@"completed":T(@"Completed",@"Completo"),@"hiatus":T(@"On hiatus",@"Em hiato"),@"cancelled":T(@"Cancelled",@"Cancelado")}; _sub.text=[NSString stringWithFormat:@"%@%@%@",_m.author?:@"",_m.author.length&&st[_m.status?:@""]?@" · ":@"",st[_m.status?:@""]?:@""];
    _desc=[UILabel new]; _desc.font=[UIFont systemFontOfSize:14]; _desc.text=_m.desc; _desc.textColor=MRText(); _desc.userInteractionEnabled=YES; [_desc addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleDesc)]]; [_head addSubview:_desc];
    _add=[self btn:@selector(addTap)]; _read=[self btn:@selector(readTap)]; _read.backgroundColor=MRAccent(); [_read setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal]; [_read setTitleColor:[UIColor colorWithWhite:1 alpha:0.5] forState:UIControlStateDisabled]; _dl=[self btn:@selector(dlTap)]; [_dl setTitle:T(@"Download…",@"Baixar…") forState:UIControlStateNormal];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"" style:UIBarButtonItemStylePlain target:self action:@selector(flip)];
    self.refreshControl=[UIRefreshControl new]; [self.refreshControl addTarget:self action:@selector(load) forControlEvents:UIControlEventValueChanged]; self.tableView.rowHeight=58;
    NSNotificationCenter *n=[NSNotificationCenter defaultCenter]; [n addObserver:self selector:@selector(soft) name:MRDownloadsChanged object:nil]; [n addObserver:self selector:@selector(refreshAll) name:MRStoreChanged object:nil];
    _all=[[MRStore shared] cachedChapters:_m.ident]; [self rebuildLangs]; [self refreshAll]; [self load];
}
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; NSMutableDictionary *i=[self item]; if([i[@"fresh"] integerValue]){ i[@"fresh"]=@0; [[MRStore shared] saveSoon]; } if(_langsUsed&&![_langsUsed isEqual:[MRStore shared].chapterLangs]) [self load]; }
- (void)viewDidLayoutSubviews{ [super viewDidLayoutSubviews]; if(_head.frame.size.width!=self.tableView.bounds.size.width) [self layoutHead]; }
- (NSMutableDictionary *)item{ return [[MRStore shared] itemForKey:_key]; }
- (void)load{
    if(_busy) return; _busy=YES; _err=nil; _langsUsed=[MRStore shared].chapterLangs; __weak MRDetailVC *w=self; [self refreshAll];
    [MRMangaDex chaptersOf:_m.ident langs:_langsUsed done:^(NSArray *c,NSError *e){
        MRDetailVC *s=w; if(!s) return; s->_busy=NO; [s.refreshControl endRefreshing];
        if(e) s->_err=e.localizedDescription; else { s->_all=c; if([s item]){ [[MRStore shared] cacheChapters:c forManga:s->_m.ident]; [s mark]; } }
        [s rebuildLangs]; [s refreshAll];
    }];
}
- (void)mark{ NSString *n=[self item][@"watermark"]?:@""; for(MRChapter *c in _all) if([c.readableAt compare:n]==NSOrderedDescending) n=c.readableAt; [self item][@"watermark"]=n; [[MRStore shared] saveSoon]; }
- (void)rebuildLangs{
    NSMutableArray *l=[NSMutableArray array]; for(NSString *x in [MRStore shared].chapterLangs) for(MRChapter *c in _all) if([c.lang isEqualToString:x]){ [l addObject:x]; break; }
    _langs=l; if(_lang&&![l containsObject:_lang]) _lang=nil; [_seg removeFromSuperview]; _seg=nil;
    if(l.count>1&&l.count<7){ NSMutableArray *t=[NSMutableArray arrayWithObject:T(@"All languages",@"Todos os idiomas")]; for(NSString *x in l) [t addObject:x.uppercaseString]; _seg=[[UISegmentedControl alloc] initWithItems:t]; _seg.selectedSegmentIndex=_lang?(NSInteger)[l indexOfObject:_lang]+1:0; [_seg addTarget:self action:@selector(segTap) forControlEvents:UIControlEventValueChanged]; [_head addSubview:_seg]; }
}
- (void)segTap{ _lang=_seg.selectedSegmentIndex>0?_langs[_seg.selectedSegmentIndex-1]:nil; [self refreshAll]; }
- (void)flip{ _asc=!_asc; [self refreshAll]; }
- (void)toggleDesc{ _open=!_open; [self layoutHead]; }
- (NSArray *)ordered{ if(!_lang) return _all?:@[]; NSMutableArray *a=[NSMutableArray array]; for(MRChapter *c in _all) if([c.lang isEqualToString:_lang]) [a addObject:c]; return a; }   // ascending
- (MRChapter *)resumeChapter{
    NSArray *o=[self ordered]; NSString *lk=[self item][@"lastKey"]; MRChapter *last=nil; double lt=0;
    for(MRChapter *c in o){ NSDictionary *p=[[MRStore shared] progressFor:c.key]; double t=[p[@"t"] doubleValue]; if(p&&(t>lt||(t==lt&&[c.key isEqual:lk]))){ lt=t; last=c; } }
    if(!last){ for(MRChapter *c in o) if(!c.externalURL.length) return c; return nil; }
    if([[MRStore shared] isRead:last.key]){ NSInteger n=MRNextChapterIndex(o,(NSInteger)[o indexOfObjectIdenticalTo:last],1); if(n!=NSNotFound) return o[n]; } return last;
}
- (void)refreshAll{
    NSArray *o=[self ordered]; _shown=_asc?o:o.reverseObjectEnumerator.allObjects; self.navigationItem.rightBarButtonItem.title=_asc?T(@"Oldest first",@"Mais antigos primeiro"):T(@"Newest first",@"Mais recentes primeiro");
    [_add setTitle:[self item]?T(@"✓ In Library",@"✓ Na biblioteca"):T(@"Add to Library",@"Adicionar à biblioteca") forState:UIControlStateNormal]; MRChapter *r=[self resumeChapter]; BOOL started=NO; for(MRChapter *c in o) if([[MRStore shared] progressFor:c.key]){ started=YES; break; }
    [_read setTitle:started?T(@"Continue",@"Continuar"):T(@"Start reading",@"Começar a ler") forState:UIControlStateNormal]; _read.enabled=r!=nil; _dl.enabled=o.count>0;
    if(!_foot){ _foot=MREmptyLabel(@""); _foot.font=[UIFont systemFontOfSize:15]; _foot.frame=CGRectMake(0,0,100,90); }
    _foot.text=_err?:(_busy&&!_all.count)?T(@"Loading chapters…",@"Carregando capítulos…"):(!_shown.count?T(@"No chapters in your languages.",@"Sem capítulos nos seus idiomas."):T(@"Chapters from MangaDex, translated by the groups named on each one",@"Capítulos do MangaDex, traduzidos pelos grupos indicados em cada um")); self.tableView.tableFooterView=_foot;
    [self layoutHead]; [self.tableView reloadData];
}
- (void)layoutHead{
    CGFloat W=self.tableView.bounds.size.width; if(W<200) return; CGFloat x=184,w=W-x-16; _cover.frame=CGRectMake(16,16,152,220); CGFloat y=16; CGSize s=[_t sizeThatFits:CGSizeMake(w,60)]; _t.frame=CGRectMake(x,y,w,s.height); y+=s.height+4; _sub.frame=CGRectMake(x,y,w,20); y+=26;
    _desc.numberOfLines=_open?0:5; s=[_desc sizeThatFits:CGSizeMake(w,CGFLOAT_MAX)]; _desc.frame=CGRectMake(x,y,w,ceil(s.height)); y+=ceil(s.height)+12; y=MAX(y,192); CGFloat bw=MIN(190,(w-20)/3); NSInteger i=0; for(UIButton *b in @[_read,_add,_dl]){ b.titleLabel.adjustsFontSizeToFitWidth=YES; b.frame=CGRectIntegral(CGRectMake(x+(bw+10)*i++,y,bw,44)); } y+=44;
    y=MAX(y,236)+14; if(_seg){ _seg.frame=CGRectMake(16,y,W-32,30); y+=42; } _head.frame=CGRectMake(0,0,W,y); self.tableView.tableHeaderView=_head;
}
- (void)soft{ for(UITableViewCell *c in self.tableView.visibleCells){ NSIndexPath *ip=[self.tableView indexPathForCell:c]; if(ip&&ip.row<(NSInteger)_shown.count) [self accessory:c for:_shown[ip.row]]; } }
- (void)accessory:(UITableViewCell *)c for:(MRChapter *)ch{
    UIButton *b=(UIButton *)c.accessoryView; if(![b isKindOfClass:[UIButton class]]){ b=[UIButton buttonWithType:UIButtonTypeSystem]; b.frame=CGRectMake(0,0,110,44); b.titleLabel.font=[UIFont systemFontOfSize:14]; b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentRight; [b addTarget:self action:@selector(accTap:event:) forControlEvents:UIControlEventTouchUpInside]; c.accessoryView=b; }
    NSNumber *p=[[MRDownloader shared] progressOf:ch.ident]; NSString *t=ch.externalURL.length?@"":MRIsDownloaded(ch.ident)?T(@"✓ Downloaded",@"✓ Baixado"):p?(p.doubleValue>0?[NSString stringWithFormat:@"%.0f%%",p.doubleValue*100]:T(@"Waiting…",@"Na fila…")):T(@"Download",@"Baixar");
    [UIView performWithoutAnimation:^{ [b setTitle:t forState:UIControlStateNormal]; [b layoutIfNeeded]; }];
}
- (void)accTap:(UIButton *)b event:(UIEvent *)e{
    NSIndexPath *ip=[self.tableView indexPathForRowAtPoint:[e.allTouches.anyObject locationInView:self.tableView]]; if(!ip||ip.row>=(NSInteger)_shown.count) return; MRChapter *c=_shown[ip.row]; if(c.externalURL.length) return; MRDownloader *d=[MRDownloader shared];
    if([d isDone:c.ident]) MRSheet(self,b,b.bounds,c.displayTitle,@[@[T(@"Delete download",@"Apagar download"),^{ [d remove:@[c.ident]]; },@YES]]); else if([d progressOf:c.ident]) MRSheet(self,b,b.bounds,c.displayTitle,@[@[T(@"Cancel download",@"Cancelar download"),^{ [d remove:@[c.ident]]; },@YES]]); else [d add:@[c] title:_m.title];
}
- (void)addTap{
    if([self item]){ MRSheet(self,_add,_add.bounds,nil,@[@[T(@"Remove from Library",@"Remover da biblioteca"),^{ [[MRStore shared] removeItem:self->_key]; },@YES]]); return; }
    [[MRStore shared] addItem:@{@"key":_key,@"kind":@"md",@"title":_m.title?:@"?",@"manga":[_m toDict]}]; if(_all&&!_busy){ [[MRStore shared] cacheChapters:_all forManga:_m.ident]; [self mark]; } [_cover setURL:[_m coverURL:256] keep:YES];
}
- (void)readTap{ MRChapter *c=[self resumeChapter]; if(c) [self openChapter:c]; }
- (void)openChapter:(MRChapter *)c{
    if(c.externalURL.length){ MRAlert(self,T(@"Not hosted on MangaDex",@"Não hospedado no MangaDex"),[NSString stringWithFormat:T(@"The publisher keeps this chapter on its own site:\n%@",@"A editora mantém este capítulo no próprio site:\n%@"),c.externalURL]); return; }
    if(![self item]&&_all) [[MRStore shared] cacheChapters:_all forManga:_m.ident];
    NSArray *o=[self ordered]; [MRReaderVC open:o at:(NSInteger)[o indexOfObjectIdenticalTo:c] series:_key title:_m.title longStrip:_m.longStrip from:self];
}
- (NSArray *)nextUnread:(NSInteger)max{      // one version of each chapter, starting where the reader is
    NSArray *o=[self ordered]; MRChapter *s=[self resumeChapter]; NSMutableArray *a=[NSMutableArray array]; NSInteger i=s?(NSInteger)[o indexOfObjectIdenticalTo:s]:NSNotFound;
    while(i!=NSNotFound&&(NSInteger)a.count<max){ MRChapter *c=o[i]; if(![[MRStore shared] isRead:c.key]&&![[MRDownloader shared] isDone:c.ident]&&![[MRDownloader shared] progressOf:c.ident]) [a addObject:c]; i=MRNextChapterIndex(o,i,1); } return a;
}
- (void)dlTap{
    void(^go)(NSInteger)=^(NSInteger n){ [[MRDownloader shared] add:[self nextUnread:n] title:self->_m.title]; };
    MRSheet(self,_dl,_dl.bounds,T(@"Download chapters you haven't read",@"Baixar capítulos não lidos"),@[@[T(@"Next 5",@"Próximos 5"),^{ go(5); }],@[T(@"Next 20",@"Próximos 20"),^{ go(20); }],@[T(@"All unread",@"Todos os não lidos"),^{ go(NSIntegerMax); }]]);
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return (NSInteger)_shown.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"c"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"]; MRChapter *ch=_shown[ip.row]; NSDictionary *p=[[MRStore shared] progressFor:ch.key]; BOOL read=[p[@"r"] boolValue];
    c.textLabel.text=ch.displayTitle; c.textLabel.font=[UIFont systemFontOfSize:16]; c.textLabel.textColor=(read||ch.externalURL.length)?MRFaint():MRText(); c.detailTextLabel.textColor=MRSub();
    NSMutableArray *d=[NSMutableArray arrayWithObject:(ch.lang?:@"").uppercaseString]; [d addObject:ch.group?:T(@"No group",@"Sem grupo")]; if(ch.readableAt.length>=10) [d addObject:[ch.readableAt substringToIndex:10]]; if(ch.externalURL.length) [d addObject:T(@"on the publisher's site",@"no site da editora")]; else if(p&&!read&&[p[@"p"] integerValue]>0) [d addObject:[NSString stringWithFormat:T(@"page %ld of %ld",@"página %ld de %ld"),[p[@"p"] longValue]+1,[p[@"c"] longValue]]];
    c.detailTextLabel.text=[d componentsJoinedByString:@" · "]; [self accessory:c for:ch]; return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip{ [t deselectRowAtIndexPath:ip animated:YES]; [self openChapter:_shown[ip.row]]; }
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip{ return YES; }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)ip{}
- (NSArray *)tableView:(UITableView *)t editActionsForRowAtIndexPath:(NSIndexPath *)ip{
    MRChapter *c=_shown[ip.row]; BOOL r=[[MRStore shared] isRead:c.key];
    UITableViewRowAction *a=[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:r?T(@"Mark unread",@"Não lido"):T(@"Mark read",@"Lido") handler:^(UITableViewRowAction *x,NSIndexPath *i){ [t setEditing:NO animated:YES]; [[MRStore shared] setRead:!r forChapters:@[c.key]]; }];
    UITableViewRowAction *b=[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:T(@"Read up to here",@"Lido até aqui") handler:^(UITableViewRowAction *x,NSIndexPath *i){ [t setEditing:NO animated:YES]; NSMutableArray *k=[NSMutableArray array]; for(MRChapter *o in [self ordered]){ [k addObject:o.key]; if(o==c) break; } [[MRStore shared] setRead:YES forChapters:k]; }]; b.backgroundColor=MRAccent(); return @[a,b];
}
@end
