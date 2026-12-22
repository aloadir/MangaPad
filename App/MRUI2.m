#import "MRUI.h"
#import "MRServer.h"
// ================================================================== Files: starting point
@implementation MRFilesVC{ NSArray *_recent; }
- (void)viewDidLoad{ [super viewDidLoad]; self.title=T(@"Files",@"Arquivos"); [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(re) name:MRStoreChanged object:nil]; }
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; [self re]; }
- (void)re{ NSMutableArray *r=[NSMutableArray array]; for(id d in [MRStore shared].recents){ MRChapter *c=[MRChapter fromDict:d]; if(c&&![c.kind isEqualToString:@"md"]) [r addObject:c]; } _recent=r; [self.tableView reloadData]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{ return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return s==0?2:s==1?1:(NSInteger)_recent.count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{ return s==0?T(@"Places",@"Locais"):s==1?T(@"Add files",@"Adicionar arquivos"):(_recent.count?T(@"Recently read",@"Lidos recentemente"):nil); }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s{ return s==1?[NSString stringWithFormat:T(@"The app opens CBZ, ZIP and PDF files, and images. With Filza, copy them to\n%@",@"O app abre arquivos CBZ, ZIP e PDF, e imagens. Com o Filza, copie-os para\n%@"),MRMangaDir()]:nil; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"c"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"]; c.accessoryType=UITableViewCellAccessoryDisclosureIndicator; c.detailTextLabel.textColor=MRSub(); c.detailTextLabel.text=nil;
    if(ip.section==2){ MRChapter *h=_recent[ip.row]; c.textLabel.text=h.displayTitle; NSDictionary *p=[[MRStore shared] progressFor:h.key]; c.detailTextLabel.text=[p[@"c"] integerValue]?[NSString stringWithFormat:T(@"page %ld of %ld",@"página %ld de %ld"),[p[@"p"] longValue]+1,[p[@"c"] longValue]]:nil; return c; }
    if(ip.section==1){ c.textLabel.text=T(@"Send files from your PC",@"Enviar arquivos do PC"); c.detailTextLabel.text=T(@"Over Wi-Fi, using the PC's browser",@"Pelo Wi-Fi, usando o navegador do PC"); return c; }
    c.textLabel.text=ip.row?@"iCloud Drive":T(@"On this iPad",@"Neste iPad"); return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip{
    [t deselectRowAtIndexPath:ip animated:YES]; if(ip.section==2){ MROpenChapter(_recent[ip.row],self); return; }
    [self.navigationController pushViewController:ip.section==1?(UIViewController *)[MRServerVC new]:[[MRBrowserVC alloc] initWithKind:ip.row?@"icloud":@"local" path:ip.row?MRICloudDir():MRMangaDir() title:ip.row?@"iCloud Drive":T(@"On this iPad",@"Neste iPad")] animated:YES];
}
@end
// ================================================================== Files: receiving from the PC
@implementation MRServerVC{ UILabel *_big,*_how,*_state,*_free; UIProgressView *_bar; NSInteger _saved; NSTimer *_tick; NSString *_addr; }
- (UILabel *)label:(CGFloat)size bold:(BOOL)b color:(UIColor *)c{ UILabel *l=[UILabel new]; l.numberOfLines=0; l.textAlignment=NSTextAlignmentCenter; l.font=b?[UIFont boldSystemFontOfSize:size]:[UIFont systemFontOfSize:size]; l.textColor=c; [self.view addSubview:l]; return l; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.title=T(@"Send files from your PC",@"Enviar arquivos do PC"); self.view.backgroundColor=MRBg(); self.edgesForExtendedLayout=UIRectEdgeNone;
    _how=[self label:18 bold:NO color:MRSub()]; _big=[self label:38 bold:YES color:MRAccent()]; _big.adjustsFontSizeToFitWidth=YES; _state=[self label:18 bold:NO color:MRText()]; _free=[self label:15 bold:NO color:MRSub()]; _bar=[[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault]; _bar.progressTintColor=MRAccent(); _bar.hidden=YES; [self.view addSubview:_bar];
    NSNotificationCenter *n=[NSNotificationCenter defaultCenter]; [n addObserver:self selector:@selector(off) name:UIApplicationDidEnterBackgroundNotification object:nil]; [n addObserver:self selector:@selector(back) name:UIApplicationWillEnterForegroundNotification object:nil];
}
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; [_tick invalidate]; }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; [self on]; }
- (void)viewWillDisappear:(BOOL)a{ [super viewWillDisappear:a]; [self off]; }
- (void)back{ if(self.view.window) [self on]; }
- (void)on{
    [UIApplication sharedApplication].idleTimerDisabled=YES; MRServer *s=[MRServer shared]; __weak MRServerVC *w=self; s.pagePath=[[NSBundle mainBundle] pathForResource:@"upload" ofType:@"html"]; s.onEvent=^(NSString *n,double f){ [w event:n f:f]; }; [s start];
    if(!_tick) _tick=[NSTimer scheduledTimerWithTimeInterval:3 target:self selector:@selector(show) userInfo:nil repeats:YES]; [self show];
}
- (void)off{ [_tick invalidate]; _tick=nil; [UIApplication sharedApplication].idleTimerDisabled=NO; MRServer *s=[MRServer shared]; s.onEvent=nil; [s stop]; _bar.hidden=YES; }
- (void)show{
    NSString *ip=[MRServer wifiAddress]; BOOL ok=ip&&[MRServer shared].running; _addr=ok?[NSString stringWithFormat:@"http://%@:%d",ip,[MRServer shared].port]:nil;
    _how.text=ok?T(@"On your PC, connected to the same Wi-Fi, type this address in the browser:",@"No PC, conectado ao mesmo Wi-Fi, digite este endereço no navegador:"):ip?T(@"The iPad couldn't start receiving files. Close this screen and open it again.",@"O iPad não conseguiu começar a receber arquivos. Feche esta tela e abra de novo."):T(@"Connect the iPad to Wi-Fi to receive files.",@"Conecte o iPad ao Wi-Fi para receber arquivos."); _big.text=_addr;
    if(!_state.text.length||!ok) _state.text=ok?T(@"Keep this screen open while you send files.",@"Mantenha esta tela aberta durante o envio."):@""; _free.text=ok?[NSString stringWithFormat:T(@"%@ free on this iPad\nWhile this screen is open, anyone on this Wi-Fi can add or delete files.",@"%@ livres neste iPad\nCom esta tela aberta, qualquer pessoa neste Wi-Fi pode adicionar ou apagar arquivos."),MRSize([MRServer freeSpace])]:nil; [self.view setNeedsLayout];
}
- (void)event:(NSString *)n f:(double)f{
    if(f>=1) _saved++; _bar.hidden=f<0||f>=1; _bar.progress=(float)MAX(0,f);
    _state.text=f<0?[NSString stringWithFormat:T(@"%@ wasn't saved",@"%@ não foi salvo"),n]:f<1?[NSString stringWithFormat:T(@"Receiving %@",@"Recebendo %@"),n]:[NSString stringWithFormat:_saved==1?T(@"Saved %@",@"Salvo: %@"):T(@"Saved %@\n%ld files received",@"Salvo: %@\n%ld arquivos recebidos"),n,(long)_saved]; [self.view setNeedsLayout];
}
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews]; CGSize b=self.view.bounds.size; CGFloat w=MIN(b.width-60,620),x=(b.width-w)/2,y=MAX(30,b.height*0.18); for(UILabel *l in @[_how,_big,_state]){ CGSize s=[l sizeThatFits:CGSizeMake(w,CGFLOAT_MAX)]; CGFloat h=l==_big?50:ceil(s.height); l.frame=CGRectIntegral(CGRectMake(x,y,w,h)); y+=h+22; }
    _bar.frame=CGRectMake(x+40,y,w-80,4); CGSize s=[_free sizeThatFits:CGSizeMake(w,CGFLOAT_MAX)]; _free.frame=CGRectIntegral(CGRectMake(x,b.height-s.height-30,w,s.height));
}
@end
// ================================================================== Files: folder browser
@interface MRBrowserVC()<UIDocumentPickerDelegate>
@end
@implementation MRBrowserVC{ NSString *_kind,*_path; NSArray *_e; NSInteger _images; NSString *_err; BOOL _loaded; NSMutableDictionary *_busy; NSTimer *_poll; }
- (instancetype)initWithKind:(NSString *)k path:(NSString *)p title:(NSString *)t{ if((self=[super initWithStyle:UITableViewStylePlain])){ _kind=[k copy]; _path=[p copy]; self.title=t; _busy=[NSMutableDictionary dictionary]; } return self; }
- (BOOL)isRoot{ return [_path isEqualToString:MRMangaDir()]||[_path isEqualToString:MRICloudDir()]; }
- (NSString *)key{ return [@"dir:" stringByAppendingString:_path]; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.tableView.rowHeight=58; self.refreshControl=[UIRefreshControl new]; [self.refreshControl addTarget:self action:@selector(load) forControlEvents:UIControlEventValueChanged]; [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(draw) name:MRStoreChanged object:nil];
}
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; [self load]; }
- (void)viewWillDisappear:(BOOL)a{ [super viewWillDisappear:a]; [_poll invalidate]; _poll=nil; }
- (void)load{
    __weak MRBrowserVC *w=self; void(^got)(NSArray *,NSInteger,NSError *)=^(NSArray *e,NSInteger n,NSError *er){ MRBrowserVC *s=w; if(!s) return; s->_loaded=YES; s->_err=er.localizedDescription; if(e){ NSMutableArray *ok=[NSMutableArray array]; for(id o in e){ NSDictionary *d=MRObj(o,[NSDictionary class]); if(MRObj(d[@"name"],[NSString class])&&MRObj(d[@"path"],[NSString class])&&MRObj(d[@"type"],[NSString class])) [ok addObject:d]; } s->_e=ok; s->_images=n; } [s.refreshControl endRefreshing]; [s draw]; };
    NSString *p=_path;
    dispatch_async(dispatch_get_global_queue(0,0),^{ NSInteger n=0; NSArray *e=MRListLocal(p,&n); dispatch_async(dispatch_get_main_queue(),^{ got(e,n,nil); }); });
}
- (void)draw{
    NSMutableArray *b=[NSMutableArray array]; if(!self.isRoot&&![_path.stringByDeletingLastPathComponent isEqualToString:MRMangaDir()]) [b addObject:[[UIBarButtonItem alloc] initWithTitle:[[MRStore shared] itemForKey:self.key]?T(@"✓ In Library",@"✓ Na biblioteca"):T(@"Add to Library",@"Adicionar à biblioteca") style:UIBarButtonItemStylePlain target:self action:@selector(lib)]];
    if([_kind isEqualToString:@"icloud"]) [b addObject:[[UIBarButtonItem alloc] initWithTitle:T(@"Import file…",@"Importar arquivo…") style:UIBarButtonItemStylePlain target:self action:@selector(pick)]];
    self.navigationItem.rightBarButtonItems=b;
    NSString *m=nil; if(_err) m=_err; else if(_loaded&&!_e.count&&!_images){ m=[_kind isEqualToString:@"icloud"]?(self.isRoot?T(@"No CBZ or PDF files, images or folders found in iCloud Drive.\n\nCheck that iCloud Drive is on in Settings › iCloud, or use “Import file…” above. If iCloud shows an error, download the file on your PC and use Files › Send files from your PC.",@"Nenhum CBZ, PDF, imagem ou pasta encontrados no iCloud Drive.\n\nConfira se o iCloud Drive está ativado em Ajustes › iCloud, ou use “Importar arquivo…” acima. Se o iCloud mostrar um erro, baixe o arquivo no PC e use Arquivos › Enviar arquivos do PC."):T(@"This folder is empty.",@"Esta pasta está vazia.")):T(@"There are no CBZ or PDF files, images or folders here.\n\nTo add some, use Files › Send files from your PC.",@"Não há arquivos CBZ ou PDF, imagens nem pastas aqui.\n\nPara adicionar, use Arquivos › Enviar arquivos do PC."); }
    self.tableView.backgroundView=m&&!_e.count?MREmptyLabel(m):nil; self.tableView.separatorStyle=m&&!_e.count?UITableViewCellSeparatorStyleNone:UITableViewCellSeparatorStyleSingleLine; [self.tableView reloadData];
}
- (void)lib{
    MRStore *s=[MRStore shared]; if([s itemForKey:self.key]){ MRSheet(self,nil,CGRectZero,nil,@[@[T(@"Remove from Library",@"Remover da biblioteca"),^{ [s removeItem:self.key]; },@YES]]); return; }
    [s addItem:@{@"key":self.key,@"kind":@"dir",@"title":_path.lastPathComponent?:@"",@"path":_path}];
}
- (void)pick{
    // Apple's own iCloud window; it can refuse to open depending on how the app was installed.
    @try{ UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.data"] inMode:UIDocumentPickerModeImport]; p.delegate=self; p.modalPresentationStyle=UIModalPresentationFormSheet; [self presentViewController:p animated:YES completion:nil]; }
    @catch(NSException *e){ MRAlert(self,T(@"The iCloud window isn't available",@"A janela do iCloud não está disponível"),T(@"Open the iCloud Drive app, tap the file, then use “Open in… MangaPad”.",@"Abra o app iCloud Drive, toque no arquivo e use “Abrir em… MangaPad”.")); }
}
- (void)documentPicker:(UIDocumentPickerViewController *)c didPickDocumentAtURL:(NSURL *)u{ [[UIApplication sharedApplication].delegate application:[UIApplication sharedApplication] openURL:u options:@{}]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return (NSInteger)_e.count+(_images>0?1:0); }
- (NSDictionary *)at:(NSIndexPath *)ip{ NSInteger i=ip.row-(_images>0?1:0); return i<0||i>=(NSInteger)_e.count?nil:_e[i]; }
- (MRChapter *)chapter:(NSDictionary *)e{ MRChapter *c=[MRChapter new]; c.kind=@"file"; c.ident=e[@"path"]; c.title=[e[@"name"] stringByDeletingPathExtension]; return c; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"c"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"]; c.accessoryView=nil; c.accessoryType=UITableViewCellAccessoryNone; c.textLabel.textColor=MRText(); c.detailTextLabel.textColor=MRSub(); c.detailTextLabel.text=nil; NSDictionary *e=[self at:ip];
    if(!e){ c.textLabel.text=[NSString stringWithFormat:T(@"Read the %ld images in this folder",@"Ler as %ld imagens desta pasta"),(long)_images]; c.textLabel.textColor=MRAccent(); return c; }
    c.textLabel.text=e[@"name"]; if([e[@"type"] isEqual:@"dir"]){ c.accessoryType=UITableViewCellAccessoryDisclosureIndicator; c.detailTextLabel.text=T(@"Folder",@"Pasta"); return c; }
    if([e[@"type"] isEqual:@"image"]){ c.detailTextLabel.text=T(@"Image",@"Imagem"); return c; }
    c.textLabel.text=[e[@"name"] stringByDeletingPathExtension]; NSDictionary *p=[[MRStore shared] progressFor:[self chapter:e].key]; NSMutableArray *d=[NSMutableArray arrayWithObject:[e[@"name"] pathExtension].uppercaseString]; unsigned long long z=[MRObj(e[@"size"],[NSNumber class]) unsignedLongLongValue]; if(z) [d addObject:MRSize(z)];
    if([p[@"r"] boolValue]){ [d addObject:T(@"read",@"lido")]; c.textLabel.textColor=MRFaint(); } else if(p) [d addObject:[NSString stringWithFormat:T(@"page %ld of %ld",@"página %ld de %ld"),[p[@"p"] longValue]+1,[p[@"c"] longValue]]];
    NSString *b=_busy[e[@"path"]]; if(b) [d addObject:b]; else if([e[@"type"] isEqual:@"cloud"]) [d addObject:T(@"in iCloud, tap to download",@"no iCloud, toque para baixar")]; c.detailTextLabel.text=[d componentsJoinedByString:@" · "];
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip{
    [t deselectRowAtIndexPath:ip animated:YES]; NSDictionary *e=[self at:ip];
    if(!e){ MRChapter *c=[MRChapter new]; c.kind=@"dir"; c.ident=_path; c.title=_path.lastPathComponent; [MRReaderVC open:@[c] at:0 series:self.key title:nil longStrip:NO from:self]; return; }
    NSString *ty=e[@"type"]; if([ty isEqual:@"dir"]){ [self.navigationController pushViewController:[[MRBrowserVC alloc] initWithKind:_kind path:e[@"path"] title:e[@"name"]] animated:YES]; return; }
    if([ty isEqual:@"cloud"]){ [self fetchCloud:e]; return; }
    if([ty isEqual:@"image"]){ [MRReaderVC openImagesIn:_path at:ip.row-1-((NSInteger)_e.count-_images) from:self]; return; }
    NSMutableArray *l=[NSMutableArray array]; NSInteger at=0; for(NSDictionary *x in _e) if([x[@"type"] isEqual:@"cbz"]){ if(x==e) at=(NSInteger)l.count; [l addObject:[self chapter:x]]; }
    [MRReaderVC open:l at:at series:self.key title:self.isRoot?self.title:_path.lastPathComponent longStrip:NO from:self];
}
- (void)fetchCloud:(NSDictionary *)e{
    NSString *p=e[@"path"]; if(_busy[p]) return; NSError *er=nil;
    if(![[NSFileManager defaultManager] startDownloadingUbiquitousItemAtURL:[NSURL fileURLWithPath:p] error:&er]){ MRAlert(self,T(@"iCloud didn't start the download",@"O iCloud não iniciou o download"),T(@"Use “Import file…” at the top, or open the iCloud Drive app, tap the file and use “Open in… MangaPad”.",@"Use “Importar arquivo…” no topo, ou abra o app iCloud Drive, toque no arquivo e use “Abrir em… MangaPad”.")); return; }
    _busy[p]=T(@"downloading from iCloud…",@"baixando do iCloud…"); [self draw]; if(!_poll) _poll=[NSTimer scheduledTimerWithTimeInterval:2 target:self selector:@selector(pollCloud) userInfo:nil repeats:YES];
}
- (void)pollCloud{ BOOL any=NO; for(NSString *p in _busy.allKeys) if([[NSFileManager defaultManager] fileExistsAtPath:p]){ [_busy removeObjectForKey:p]; any=YES; } if(!_busy.count){ [_poll invalidate]; _poll=nil; } if(any) [self load]; }
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip{ return [_kind isEqualToString:@"local"]&&[self at:ip]!=nil; }
- (NSString *)tableView:(UITableView *)t titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)ip{ return T(@"Delete",@"Apagar"); }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)ip{
    NSDictionary *e=[self at:ip]; if(s!=UITableViewCellEditingStyleDelete||!e) return; MRAskDelete(self,e,^{ [t setEditing:NO animated:YES]; [self load]; });
}
@end
// ================================================================== Updates
@implementation MRUpdatesVC{ NSArray *_u; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.title=T(@"Updates",@"Novidades"); self.tableView.rowHeight=58; self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:T(@"Check now",@"Verificar agora") style:UIBarButtonItemStylePlain target:[MRUpdater shared] action:@selector(check)]; self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:T(@"Clear",@"Limpar") style:UIBarButtonItemStylePlain target:self action:@selector(clear)];
    for(NSString *n in @[MRStoreChanged,MRUpdaterChanged]) [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(re) name:n object:nil];
}
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; [self re]; }
- (void)viewDidAppear:(BOOL)a{ [super viewDidAppear:a]; if([MRStore shared].unseenUpdates) [MRStore shared].unseenUpdates=0; }
- (void)clear{ [[MRStore shared] clearUpdates]; }
- (void)re{ if(!self.isViewLoaded) return; _u=[MRStore shared].updates; self.navigationItem.leftBarButtonItem.enabled=_u.count>0; self.navigationItem.rightBarButtonItem.enabled=![MRUpdater shared].running; self.tableView.backgroundView=_u.count?nil:MREmptyLabel(T(@"No new chapters.\n\nThe app checks the MangaDex series in your library\nwhen you open it.",@"Nenhum capítulo novo.\n\nO app verifica as séries do MangaDex da sua biblioteca\nquando você o abre.")); self.tableView.separatorStyle=_u.count?UITableViewCellSeparatorStyleSingleLine:UITableViewCellSeparatorStyleNone; [self.tableView reloadData]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{ return 1; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{
    NSString *st=[MRUpdater shared].status; double l=[MRStore shared].lastCheck; if(!st&&!l) return T(@"Not checked yet",@"Ainda não verificado"); if([MRUpdater shared].running||!l) return st;
    NSString *w=[NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:l] dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle]; w=[NSString stringWithFormat:T(@"Last check: %@",@"Última verificação: %@"),w]; return st?[NSString stringWithFormat:@"%@ · %@",st,w]:w;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return (NSInteger)_u.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"c"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"]; NSDictionary *u=_u[ip.row]; MRChapter *h=[MRChapter fromDict:u[@"chapter"]]; c.textLabel.text=[NSString stringWithFormat:@"%@ · %@",u[@"title"],h.displayTitle]; c.textLabel.textColor=[[MRStore shared] isRead:h.key]?MRFaint():MRText(); c.detailTextLabel.textColor=MRSub(); c.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@ · %@",(h.lang?:@"").uppercaseString,h.group?:T(@"No group",@"Sem grupo"),h.readableAt.length>=10?[h.readableAt substringToIndex:10]:@""]; return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip{ [t deselectRowAtIndexPath:ip animated:YES]; MRChapter *h=[MRChapter fromDict:_u[ip.row][@"chapter"]]; if(h) MROpenChapter(h,self); }
@end
// ================================================================== Downloads
@implementation MRDownloadsVC{ NSArray *_q,*_f,*_m; }
- (void)viewDidLoad{ [super viewDidLoad]; self.title=T(@"Downloads",@"Downloads"); [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(re) name:MRDownloadsChanged object:nil]; [self re]; }
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)re{ MRDownloader *d=[MRDownloader shared]; if(self.tableView.editing) return; _q=d.queue; _f=d.failed; _m=d.mangaFolders; self.navigationItem.rightBarButtonItem=_f.count?[[UIBarButtonItem alloc] initWithTitle:T(@"Try failed again",@"Tentar as falhas") style:UIBarButtonItemStylePlain target:d action:@selector(retryFailed)]:nil; [self.tableView reloadData]; }
- (NSArray *)sec:(NSInteger)s{ return s==0?_q:s==1?_f:_m; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{ return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return (NSInteger)[self sec:s].count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{ if(s<2&&![self sec:s].count) return nil; return s==0?T(@"Downloading",@"Baixando"):s==1?T(@"Failed",@"Falharam"):T(@"On this iPad",@"Neste iPad"); }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s{ return s==2?(_m.count?T(@"Swipe a row to delete it.",@"Deslize uma linha para apagar."):T(@"Nothing downloaded yet.",@"Nada baixado ainda.")):nil; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"c"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"]; c.selectionStyle=UITableViewCellSelectionStyleNone; c.detailTextLabel.textColor=MRSub(); NSDictionary *d=[self sec:ip.section][ip.row]; c.textLabel.text=d[@"title"];
    if(ip.section==2){ long n=[d[@"count"] longValue]; c.detailTextLabel.text=[NSString stringWithFormat:n==1?T(@"%ld chapter",@"%ld capítulo"):T(@"%ld chapters",@"%ld capítulos"),n]; return c; } MRChapter *h=[MRChapter fromDict:d[@"c"]]; double p=[[MRDownloader shared] progressOf:h.ident].doubleValue;
    c.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",h.displayTitle,ip.section==1?d[@"error"]:p>0?[NSString stringWithFormat:@"%.0f%%",p*100]:T(@"waiting",@"na fila")]; return c;
}
- (NSString *)tableView:(UITableView *)t titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)ip{ return ip.section==2?T(@"Delete",@"Apagar"):T(@"Cancel",@"Cancelar"); }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)ip{ NSDictionary *d=[self sec:ip.section][ip.row]; if(ip.section==2) [[MRDownloader shared] removeManga:d[@"id"]]; else [[MRDownloader shared] remove:@[d[@"c"][@"ident"]]]; dispatch_async(dispatch_get_main_queue(),^{ [t setEditing:NO animated:NO]; [self re]; }); }
@end
// ================================================================== Settings
@implementation MRSettingsVC{ NSString *_cache; }
- (void)viewDidLoad{ [super viewDidLoad]; self.title=T(@"Settings",@"Ajustes"); }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; [self.tableView reloadData]; [self size]; }
- (void)size{ dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW,0),^{ NSString *s=MRSize(MRDirSize(MRCacheDir())); dispatch_async(dispatch_get_main_queue(),^{ self->_cache=s; [self.tableView reloadData]; }); }); }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{ return 6; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return [@[@1,@2,@3,@2,@1,@1][s] integerValue]; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{ return @[T(@"Appearance",@"Aparência"),T(@"Languages",@"Idiomas"),T(@"Reading",@"Leitura"),@"MangaDex",T(@"Files",@"Arquivos"),T(@"About",@"Sobre")][s]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s{
    if(s==2) return T(@"The mode for new series. You can change it for each series inside the reader.",@"O modo para séries novas. Você pode mudar em cada série dentro do leitor."); if(s==3) return T(@"Data saver loads lighter pages, still sharper than this iPad's screen. Turn it off for more detail when zooming.",@"A economia de dados carrega páginas mais leves, suficientes para a tela deste iPad. Desative para mais detalhe no zoom.");
    if(s==5) return T(@"Series, covers and chapters come from MangaDex and the scanlation groups credited on each chapter. This app isn't affiliated with MangaDex.",@"Séries, capas e capítulos vêm do MangaDex e dos grupos de scanlation creditados em cada capítulo. Este app não é afiliado ao MangaDex."); return nil;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil]; MRStore *s=[MRStore shared]; NSInteger k=(ip.section-1)*10+ip.row; c.accessoryType=UITableViewCellAccessoryDisclosureIndicator; NSString *a=nil,*b=nil; NSNumber *sw=nil;
    switch(k){
        case -10: { a=T(@"Theme",@"Tema"); UISegmentedControl *g=[[UISegmentedControl alloc] initWithItems:@[T(@"Light",@"Claro"),T(@"Dark gray",@"Cinza escuro"),T(@"Black",@"Preto")]]; g.frame=CGRectMake(0,0,330,30); g.selectedSegmentIndex=s.theme; [g addTarget:self action:@selector(theme:) forControlEvents:UIControlEventValueChanged]; c.accessoryView=g; c.selectionStyle=UITableViewCellSelectionStyleNone; break; }
        case 0: a=T(@"App language",@"Idioma do app"); b=MRIsPT()?@"Português":@"English"; break;
        case 1: a=T(@"Chapter languages",@"Idiomas dos capítulos"); b=[[s.chapterLangs componentsJoinedByString:@", "] uppercaseString]; break;
        case 10: a=T(@"Reading mode",@"Modo de leitura"); b=[self modeName:s.readMode]; break;
        case 11: a=T(@"Two pages in landscape",@"Duas páginas em paisagem"); sw=@(s.twoUp); break;
        case 12: a=T(@"Keep the screen on while reading",@"Manter a tela ligada durante a leitura"); sw=@(s.keepAwake); break;
        case 20: a=T(@"Data saver",@"Economia de dados"); sw=@(s.dataSaver); break;
        case 21: a=T(@"Check for new chapters when the app opens",@"Procurar capítulos novos ao abrir o app"); sw=@(s.autoCheck); break;
        case 30: a=T(@"Clear temporary pages",@"Limpar páginas temporárias"); b=_cache; c.accessoryType=UITableViewCellAccessoryNone; break;
        case 40: a=@"MangaPad"; b=MR_VERSION; c.accessoryType=UITableViewCellAccessoryNone; c.selectionStyle=UITableViewCellSelectionStyleNone; break;
    }
    c.textLabel.text=a; c.detailTextLabel.text=b; if(sw){ UISwitch *w=[UISwitch new]; w.on=sw.boolValue; w.tag=k; w.onTintColor=MRAccent(); [w addTarget:self action:@selector(sw:) forControlEvents:UIControlEventValueChanged]; c.accessoryView=w; c.selectionStyle=UITableViewCellSelectionStyleNone; } return c;
}
- (void)theme:(UISegmentedControl *)g{ [MRStore shared].theme=g.selectedSegmentIndex; MRRebuildUI(); }
- (NSString *)modeName:(NSString *)m{ return [m isEqualToString:@"rtl"]?T(@"Right to left",@"Da direita para a esquerda"):[m isEqualToString:@"ltr"]?T(@"Left to right",@"Da esquerda para a direita"):T(@"Vertical scroll",@"Rolagem vertical"); }
- (void)sw:(UISwitch *)w{ MRStore *s=[MRStore shared]; if(w.tag==11) s.twoUp=w.on; else if(w.tag==12) s.keepAwake=w.on; else if(w.tag==20) s.dataSaver=w.on; else if(w.tag==21) s.autoCheck=w.on; }
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip{
    [t deselectRowAtIndexPath:ip animated:YES]; NSInteger k=(ip.section-1)*10+ip.row; UITableViewCell *c=[t cellForRowAtIndexPath:ip]; MRStore *s=[MRStore shared];
    if(k==0) MRSheet(self,c,c.bounds,nil,@[@[@"English",^{ s.uiLang=@"en"; MRRebuildUI(); }],@[@"Português",^{ s.uiLang=@"pt"; MRRebuildUI(); }]]);
    else if(k==1) [self.navigationController pushViewController:[[MRLangsVC alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];
    else if(k==10){ NSMutableArray *a=[NSMutableArray array]; for(NSString *m in @[@"rtl",@"ltr",@"vertical"]) [a addObject:@[[self modeName:m],^{ s.readMode=m; [t reloadData]; }]]; MRSheet(self,c,c.bounds,nil,a); }
    else if(k==30){ dispatch_async(dispatch_get_global_queue(0,0),^{ for(NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:MRCacheDir() error:NULL]) [[NSFileManager defaultManager] removeItemAtPath:[MRCacheDir() stringByAppendingPathComponent:f] error:NULL]; [self size]; }); }
}
@end
@implementation MRLangsVC{ NSMutableArray *_on; NSArray *_all; }
- (void)viewDidLoad{ [super viewDidLoad]; self.title=T(@"Chapter languages",@"Idiomas dos capítulos"); _on=[[MRStore shared].chapterLangs mutableCopy]; _all=MRAllLangs(); }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{ return (NSInteger)_all.count; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s{ return T(@"Search, chapter lists and update checks use these languages.",@"A busca, as listas de capítulos e a verificação de novidades usam estes idiomas."); }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip{ UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"c"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"]; NSString *l=_all[ip.row]; c.textLabel.text=MRLangName(l); c.accessoryType=[_on containsObject:l]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone; return c; }
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip{ [t deselectRowAtIndexPath:ip animated:YES]; NSString *l=_all[ip.row]; if([_on containsObject:l]){ if(_on.count==1) return; [_on removeObject:l]; } else [_on addObject:l]; [MRStore shared].chapterLangs=_on; [t reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone]; }
@end
