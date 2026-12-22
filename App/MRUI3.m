#import "MRUI.h"
static void askName(UIViewController *vc,NSString *title,NSString *initial,NSString *ok,void(^done)(NSString *)){
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert]; __weak UIAlertController *w=a;
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.text=initial; f.placeholder=T(@"Series name",@"Nome da série"); f.clearButtonMode=UITextFieldViewModeWhileEditing; f.autocapitalizationType=UITextAutocapitalizationTypeWords; }];
    [a addAction:[UIAlertAction actionWithTitle:T(@"Cancel",@"Cancelar") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:ok style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ NSString *t=[w.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]; if(t.length) done(t); }]]; [vc presentViewController:a animated:YES completion:nil];
}
static void put(UIViewController *vc,NSArray *paths,NSString *folder,void(^done)(void)){ NSError *e=nil; NSInteger n=MRMoveInto(paths,folder,&e); if(e||n==0) MRAlert(vc,T(@"Some files couldn't be moved",@"Alguns arquivos não puderam ser movidos"),e.localizedDescription); else if(done) done(); }
void MRAskGroup(UIViewController *vc,NSArray *paths,void(^done)(void)){
    NSString *root=MRMangaDir(); NSMutableArray *items=[NSMutableArray array];
    [items addObject:@[T(@"New group…",@"Novo grupo…"),^{ dispatch_async(dispatch_get_main_queue(),^{ askName(vc,T(@"Name of the group",@"Nome do grupo"),MRSharedName(paths),T(@"Group",@"Agrupar"),^(NSString *n){ put(vc,paths,[root stringByAppendingPathComponent:MRSafeName(n)],done); }); }); }]];
    for(NSDictionary *e in MRListLocal(root,NULL)) if([e[@"type"] isEqual:@"dir"]) [items addObject:@[e[@"name"],^{ dispatch_async(dispatch_get_main_queue(),^{ put(vc,paths,e[@"path"],done); }); }]];
    MRSheet(vc,nil,CGRectZero,T(@"Add to which group?",@"Adicionar a qual grupo?"),items);
}
void MRAskRenameGroup(UIViewController *vc,NSString *path,void(^done)(NSString *)){
    dispatch_async(dispatch_get_main_queue(),^{ askName(vc,T(@"Name of the group",@"Nome do grupo"),path.lastPathComponent,T(@"Rename",@"Renomear"),^(NSString *n){ NSError *e=nil; NSString *to=MRRenameGroup(path,n,&e); if(!to) MRAlert(vc,nil,e.localizedDescription); else if(done) done(to); }); });
}
void MRAskUngroup(UIViewController *vc,NSString *path,void(^done)(void)){
    dispatch_async(dispatch_get_main_queue(),^{
        UIAlertController *a=[UIAlertController alertControllerWithTitle:[NSString stringWithFormat:T(@"Ungroup “%@”?",@"Desagrupar “%@”?"),path.lastPathComponent] message:T(@"Its files go back to Imported files. Nothing is deleted.",@"Os arquivos voltam para Arquivos importados. Nada é apagado.") preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:T(@"Cancel",@"Cancelar") style:UIAlertActionStyleCancel handler:nil]]; [a addAction:[UIAlertAction actionWithTitle:T(@"Ungroup",@"Desagrupar") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ NSError *e=nil; if(!MRUngroup(path,&e)) MRAlert(vc,T(@"Some files couldn't be moved",@"Alguns arquivos não puderam ser movidos"),e.localizedDescription); else if(done) done(); }]]; [vc presentViewController:a animated:YES completion:nil];
    });
}
// ================================================================== choosing files
@implementation MRPickVC{ NSString *_group; NSArray *_e; NSMutableSet *_on; }
- (instancetype)initWithGroup:(NSString *)p{ if((self=[super initWithStyle:UITableViewStylePlain])){ _group=[p copy]; _on=[NSMutableSet set]; } return self; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.title=_group?_group.lastPathComponent:T(@"Choose files",@"Escolher arquivos"); self.tableView.rowHeight=54; NSMutableArray *l=[NSMutableArray array]; for(NSDictionary *e in MRListLocal(MRMangaDir(),NULL)) if([e[@"type"] isEqual:@"cbz"]||[e[@"type"] isEqual:@"image"]) [l addObject:e]; _e=l;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"" style:UIBarButtonItemStyleDone target:self action:@selector(ok)]; [self count]; if(!_e.count) self.tableView.backgroundView=MREmptyLabel(T(@"All your files are already in groups.",@"Todos os seus arquivos já estão em grupos."));
}
- (void)count{ self.navigationItem.rightBarButtonItem.title=[NSString stringWithFormat:_group?T(@"Add (%ld)",@"Adicionar (%ld)"):T(@"Group (%ld)",@"Agrupar (%ld)"),(long)_on.count]; self.navigationItem.rightBarButtonItem.enabled=_on.count>0; }
- (void)ok{
    NSMutableArray *p=[NSMutableArray array]; for(NSDictionary *e in _e) if([_on containsObject:e[@"path"]]) [p addObject:e[@"path"]]; if(!p.count) return; UINavigationController *n=self.navigationController;
    if(_group) put(self,p,_group,^{ [n popViewControllerAnimated:YES]; }); else MRAskGroup(self,p,^{ [n popViewControllerAnimated:YES]; });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return (NSInteger)_e.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{ UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"c"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"c"]; NSDictionary *e=_e[ip.row]; c.textLabel.text=[e[@"name"] stringByDeletingPathExtension]; c.textLabel.textColor=MRText(); c.detailTextLabel.text=[e[@"name"] pathExtension].uppercaseString; c.accessoryType=[_on containsObject:e[@"path"]]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone; return c; }
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip{ [t deselectRowAtIndexPath:ip animated:YES]; NSString *p=_e[ip.row][@"path"]; if([_on containsObject:p]) [_on removeObject:p]; else [_on addObject:p]; [t cellForRowAtIndexPath:ip].accessoryType=[_on containsObject:p]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone; [self count]; }
@end
// ================================================================== page of a group
@interface MRGroupHead : UICollectionReusableView
@property(nonatomic,strong) UIButton *read; @property(nonatomic,strong) UILabel *info;
@end
@implementation MRGroupHead
- (instancetype)initWithFrame:(CGRect)f{ if((self=[super initWithFrame:f])){ _read=[UIButton buttonWithType:UIButtonTypeSystem]; _read.titleLabel.font=[UIFont boldSystemFontOfSize:16]; _read.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail; _read.backgroundColor=MRAccent(); [_read setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal]; _read.layer.cornerRadius=6; _read.contentEdgeInsets=UIEdgeInsetsMake(0,18,0,18); [self addSubview:_read]; _info=[UILabel new]; _info.font=[UIFont systemFontOfSize:15]; _info.textColor=MRSub(); [self addSubview:_info]; } return self; }
- (void)layoutSubviews{ [super layoutSubviews]; CGFloat W=self.bounds.size.width,w=_read.hidden?0:MIN(MAX(180,[_read sizeThatFits:CGSizeMake(CGFLOAT_MAX,44)].width),W*0.6); _read.frame=CGRectIntegral(CGRectMake(16,16,w,44)); _info.frame=CGRectMake(w?w+32:16,16,MAX(0,W-(w?w+48:32)),44); }
@end
@implementation MRGroupVC{ NSString *_path; NSArray *_items; NSInteger _scan; }
- (instancetype)initWithPath:(NSString *)p{ if((self=[super initWithCollectionViewLayout:MRGridLayout()])) _path=[p copy]; return self; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.title=_path.lastPathComponent; UICollectionView *c=self.collectionView; c.backgroundColor=MRBg(); c.indicatorStyle=MRIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault; c.alwaysBounceVertical=YES; [c registerClass:[MRGridCell class] forCellWithReuseIdentifier:@"c"]; [c registerClass:[MRGroupHead class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"h"];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:T(@"Edit group",@"Editar grupo") style:UIBarButtonItemStylePlain target:self action:@selector(edit)]; [c addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(hold:)]];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:MRStoreChanged object:nil];
}
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewDidLayoutSubviews{ [super viewDidLayoutSubviews]; MRFitGrid(self.collectionView); }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; [self reload]; }
- (void)viewDidAppear:(BOOL)a{ [super viewDidAppear:a]; [self gone]; }
- (BOOL)gone{ if([[NSFileManager defaultManager] fileExistsAtPath:_path]) return NO; UINavigationController *n=self.navigationController; if(n.topViewController==self) [n popViewControllerAnimated:YES]; return YES; }     // renamed or deleted from the PC
- (void)reload{
    NSInteger k=++_scan; NSString *p=_path; __weak MRGroupVC *w=self;
    dispatch_async(dispatch_get_global_queue(0,0),^{ NSArray *i=MRFolderItems(p); dispatch_async(dispatch_get_main_queue(),^{ MRGroupVC *s=w; if(!s||s->_scan!=k) return; s->_items=i; s.collectionView.backgroundView=i.count?nil:MREmptyLabel(T(@"This group is empty.\n\nUse “Edit group” to add files.",@"Este grupo está vazio.\n\nUse “Editar grupo” para adicionar arquivos.")); [s.collectionView reloadData]; }); });
}
- (NSArray *)chapters{ NSMutableArray *l=[NSMutableArray array]; for(NSDictionary *i in _items) if([i[@"type"] isEqual:@"cbz"]){ MRChapter *c=[MRChapter new]; c.kind=@"file"; c.ident=i[@"path"]; c.title=[i[@"name"] stringByDeletingPathExtension]; [l addObject:c]; } return l; }
- (NSInteger)resumeIn:(NSArray *)l{       // the last file you were reading, or the one after it if you finished it
    NSInteger at=-1; double t=0; for(NSUInteger i=0;i<l.count;i++){ double x=[[[MRStore shared] progressFor:[l[i] key]][@"t"] doubleValue]; if(x>t){ t=x; at=(NSInteger)i; } } if(at<0) return 0;
    if([[MRStore shared] isRead:[l[at] key]]&&at+1<(NSInteger)l.count) at++; return at;
}
- (void)open:(NSInteger)i of:(NSArray *)l{ [MRReaderVC open:l at:i series:[@"dir:" stringByAppendingString:_path] title:_path.lastPathComponent longStrip:NO from:self]; }
- (void)readTap{ NSArray *l=[self chapters]; if(l.count) [self open:[self resumeIn:l] of:l]; }
- (NSInteger)collectionView:(UICollectionView *)c numberOfItemsInSection:(NSInteger)s{ return (NSInteger)_items.count; }
- (CGSize)collectionView:(UICollectionView *)c layout:(UICollectionViewLayout *)l referenceSizeForHeaderInSection:(NSInteger)s{ return CGSizeMake(c.bounds.size.width,_items.count?66:0); }
- (UICollectionReusableView *)collectionView:(UICollectionView *)c viewForSupplementaryElementOfKind:(NSString *)k atIndexPath:(NSIndexPath *)ip{
    MRGroupHead *h=[c dequeueReusableSupplementaryViewOfKind:k withReuseIdentifier:@"h" forIndexPath:ip]; [h.read removeTarget:nil action:NULL forControlEvents:UIControlEventAllEvents]; [h.read addTarget:self action:@selector(readTap) forControlEvents:UIControlEventTouchUpInside];
    NSArray *l=[self chapters]; NSInteger done=0; BOOL started=NO; for(MRChapter *x in l){ if([[MRStore shared] isRead:x.key]) done++; if([[MRStore shared] progressFor:x.key]) started=YES; } h.read.hidden=!l.count;
    if(l.count){ NSString *n=[l[[self resumeIn:l]] displayTitle]; [UIView performWithoutAnimation:^{ [h.read setTitle:[NSString stringWithFormat:started?T(@"Continue: %@",@"Continuar: %@"):T(@"Start: %@",@"Começar: %@"),n] forState:UIControlStateNormal]; [h.read layoutIfNeeded]; }]; }
    h.info.text=l.count?[NSString stringWithFormat:T(@"%ld of %ld read",@"%ld de %ld lidos"),(long)done,(long)l.count]:nil; [h setNeedsLayout]; return h;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip{ MRGridCell *c=[cv dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:ip]; MRFillFileCell(c,_items[ip.item]); return c; }
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip{
    NSDictionary *i=_items[ip.item]; NSString *ty=i[@"type"];
    if([ty isEqual:@"cbz"]){ NSArray *l=[self chapters]; for(NSUInteger k=0;k<l.count;k++) if([[l[k] ident] isEqualToString:i[@"path"]]){ [self open:(NSInteger)k of:l]; return; } return; }
    if([ty isEqual:@"images"]||([i[@"books"] integerValue]==0&&[i[@"images"] integerValue]>0)){ [MRReaderVC openImagesIn:i[@"path"] at:-1 from:self]; return; }
    [self.navigationController pushViewController:[[MRGroupVC alloc] initWithPath:i[@"path"]] animated:YES];
}
- (void)edit{
    UIView *b=self.navigationController.navigationBar; __weak MRGroupVC *w=self; UINavigationController *n=self.navigationController;
    MRSheet(self,b,CGRectMake(b.bounds.size.width-60,b.bounds.size.height-6,1,1),nil,@[@[T(@"Add files…",@"Adicionar arquivos…"),^{ [n pushViewController:[[MRPickVC alloc] initWithGroup:w.path] animated:YES]; }],
        @[T(@"Rename…",@"Renomear…"),^{ MRAskRenameGroup(w,w.path,^(NSString *to){ [w setPath:to]; }); }],@[T(@"Ungroup…",@"Desagrupar…"),^{ MRAskUngroup(w,w.path,^{ [w gone]; }); }]]);
}
- (NSString *)path{ return _path; }
- (void)setPath:(NSString *)p{ _path=[p copy]; self.title=p.lastPathComponent; [self reload]; }
- (void)hold:(UILongPressGestureRecognizer *)g{
    if(g.state!=UIGestureRecognizerStateBegan) return; NSIndexPath *ip=[self.collectionView indexPathForItemAtPoint:[g locationInView:self.collectionView]]; if(!ip) return; NSDictionary *i=_items[ip.item]; if([i[@"type"] isEqual:@"images"]) return; UIView *c=[self.collectionView cellForItemAtIndexPath:ip]; NSString *p=i[@"path"]; NSMutableArray *o=[NSMutableArray array];
    if([i[@"type"] isEqual:@"cbz"]){ NSString *k=[@"file:" stringByAppendingString:p]; BOOL r=[[MRStore shared] isRead:k]; [o addObject:@[r?T(@"Mark as unread",@"Marcar como não lido"):T(@"Mark as read",@"Marcar como lido"),^{ [[MRStore shared] setRead:!r forChapters:@[k]]; }]]; }
    [o addObject:@[T(@"Remove from group",@"Tirar do grupo"),^{ NSError *e=nil; if(!MRMoveInto(@[p],self->_path.stringByDeletingLastPathComponent,&e)) MRAlert(self,nil,e.localizedDescription); }]];
    [o addObject:@[T(@"Delete from iPad…",@"Apagar do iPad…"),^{ dispatch_async(dispatch_get_main_queue(),^{ MRAskDelete(self,i,^{ [self reload]; }); }); },@YES]]; MRSheet(self,c,c.bounds,[i[@"name"] stringByDeletingPathExtension],o);
}
@end
