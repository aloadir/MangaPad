#import <math.h>
#import "MRUI.h"
#import "MRWebSources.h"

@interface MRSourceBrowserVC : UIViewController
- (instancetype)initWithURL:(NSString *)url title:(NSString *)title;
@end

@implementation MRSourceBrowserVC {
    NSString *_initialURL;
    UIWebView *_webView;
}
- (instancetype)initWithURL:(NSString *)url title:(NSString *)title {
    if ((self = [super init])) {
        _initialURL = [url copy];
        self.title = title;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = MRBg();
    _webView = [[UIWebView alloc] initWithFrame:self.view.bounds];
    _webView.autoresizingMask = UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    _webView.scalesPageToFit = YES;
    _webView.backgroundColor = MRBg();
    [self.view addSubview:_webView];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadPage)];
    NSURL *url = [NSURL URLWithString:_initialURL];
    if (url) [_webView loadRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:30]];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.toolbarHidden = NO;
    UIBarButtonItem *back = [[UIBarButtonItem alloc] initWithTitle:T(@"Back", @"Voltar") style:UIBarButtonItemStylePlain target:self action:@selector(goBack)];
    UIBarButtonItem *forward = [[UIBarButtonItem alloc] initWithTitle:T(@"Forward", @"Avançar") style:UIBarButtonItemStylePlain target:self action:@selector(goForward)];
    UIBarButtonItem *space = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    self.toolbarItems = @[back, space, forward];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    self.navigationController.toolbarHidden = YES;
}
- (void)goBack { if (_webView.canGoBack) [_webView goBack]; }
- (void)goForward { if (_webView.canGoForward) [_webView goForward]; }
- (void)reloadPage { [_webView reload]; }
@end

void MROpenSourceURL(NSString *url, NSString *title, UIViewController *from) {
    if (!url.length || !from.navigationController) return;
    MRSourceBrowserVC *browser = [[MRSourceBrowserVC alloc] initWithURL:url title:title];
    [from.navigationController pushViewController:browser animated:YES];
}

@interface MRSourceSearchVC () <UISearchBarDelegate>
@end

@implementation MRSourceSearchVC {
    UISearchBar *_searchBar;
    UISegmentedControl *_sourceControl;
    UIView *_header;
    NSMutableArray *_rows;
    NSMutableArray *_requests;
    NSInteger _generation;
    NSString *_status;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = T(@"Manga sources", @"Fontes de mangá");
    self.tableView.backgroundColor = MRBg();
    self.tableView.rowHeight = 64;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    _rows = [NSMutableArray array];
    _requests = [NSMutableArray array];

    _header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 94)];
    _header.backgroundColor = MRBg();
    _sourceControl = [[UISegmentedControl alloc] initWithItems:@[@"All", @"MangaFire", @"Mangago", @"MangaHere", @"Demonic"]];
    _sourceControl.selectedSegmentIndex = 0;
    [_sourceControl addTarget:self action:@selector(sourceChanged) forControlEvents:UIControlEventValueChanged];
    [_header addSubview:_sourceControl];

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectZero];
    _searchBar.placeholder = T(@"Search manga sources", @"Buscar nas fontes");
    _searchBar.delegate = self;
    if (MRIsDark()) {
        _searchBar.searchBarStyle = UISearchBarStyleMinimal;
        _searchBar.keyboardAppearance = UIKeyboardAppearanceDark;
        for (UIView *a in _searchBar.subviews) for (UIView *f in [a.subviews arrayByAddingObject:a]) {
            if ([f isKindOfClass:[UITextField class]]) [(UITextField *)f setTextColor:MRText()];
        }
    }
    [_header addSubview:_searchBar];
    self.tableView.tableHeaderView = _header;

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:T(@"Browse", @"Abrir") style:UIBarButtonItemStylePlain target:self action:@selector(browseSelected)];
    [self showShortcuts];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.tableView.bounds.size.width;
    if (w < 120) return;
    _sourceControl.frame = CGRectMake(12, 7, w - 24, 30);
    _searchBar.frame = CGRectMake(0, 39, w, 50);
    if (fabs(_header.frame.size.width - w) > 1) {
        _header.frame = CGRectMake(0, 0, w, 94);
        self.tableView.tableHeaderView = _header;
    }
}
- (void)dealloc {
    for (MRRequest *r in _requests) [r cancel];
}
- (NSString *)selectedSource {
    NSInteger i = _sourceControl.selectedSegmentIndex;
    NSArray *ids = MRWebSourceIDs();
    return (i > 0 && i <= (NSInteger)ids.count) ? ids[i - 1] : nil;
}
- (void)cancelSearches {
    for (MRRequest *r in _requests) [r cancel];
    [_requests removeAllObjects];
}
- (MRWebManga *)shortcut:(NSString *)sourceID title:(NSString *)title url:(NSString *)url subtitle:(NSString *)subtitle {
    MRWebManga *m = [MRWebManga new];
    m.sourceID = sourceID;
    m.sourceName = MRWebSourceName(sourceID);
    m.title = title;
    m.url = url;
    m.subtitle = subtitle;
    m.shortcut = YES;
    return m;
}
- (void)showShortcuts {
    _generation++;
    [self cancelSearches];
    [_rows removeAllObjects];
    for (NSString *sourceID in MRWebSourceIDs()) {
        [_rows addObject:[self shortcut:sourceID
                                 title:[NSString stringWithFormat:T(@"Browse %@", @"Abrir %@"), MRWebSourceName(sourceID)]
                                   url:MRWebSourceHomeURL(sourceID)
                              subtitle:T(@"Open this source in the in-app browser", @"Abrir esta fonte no navegador do app")]];
    }
    _status = T(@"Search all sources together, or choose one source to browse it on its own.", @"Busque em todas as fontes ou escolha uma para navegar individualmente.");
    self.tableView.backgroundView = MREmptyLabel(_status);
    [self.tableView reloadData];
}
- (void)sourceChanged {
    NSString *q = [_searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (q.length) [self search];
    else [self showShortcuts];
}
- (void)browseSelected {
    NSString *sourceID = [self selectedSource] ?: MRWebSourceIDs().firstObject;
    NSString *q = [_searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *url = q.length ? MRWebSourceSearchURL(sourceID, q) : MRWebSourceHomeURL(sourceID);
    [self.navigationController pushViewController:[[MRSourceBrowserVC alloc] initWithURL:url title:MRWebSourceName(sourceID)] animated:YES];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar {
    [bar resignFirstResponder];
    [self search];
}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text {
    if (!text.length) [self showShortcuts];
}
- (void)search {
    NSString *query = [_searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!query.length) { [self showShortcuts]; return; }

    _generation++;
    NSInteger generation = _generation;
    [self cancelSearches];
    [_rows removeAllObjects];
    _status = T(@"Searching…", @"Buscando…");
    self.tableView.backgroundView = MREmptyLabel(_status);
    [self.tableView reloadData];

    NSArray *allIDs = MRWebSourceIDs();
    NSString *one = [self selectedSource];
    NSArray *sourceIDs = one ? @[one] : allIDs;
    NSMutableDictionary *resultsBySource = [NSMutableDictionary dictionary];
    NSMutableDictionary *errorsBySource = [NSMutableDictionary dictionary];
    dispatch_group_t group = dispatch_group_create();
    __weak MRSourceSearchVC *weakSelf = self;

    for (NSString *sourceID in sourceIDs) {
        dispatch_group_enter(group);
        MRRequest *request = MRWebSourceSearch(sourceID, query, ^(NSArray *results, NSError *error) {
            MRSourceSearchVC *strongSelf = weakSelf;
            if (strongSelf && strongSelf->_generation == generation) {
                resultsBySource[sourceID] = results ?: @[];
                if (error) errorsBySource[sourceID] = error.localizedDescription ?: @"Unavailable";
            }
            dispatch_group_leave(group);
        });
        if (request) [_requests addObject:request];
    }

    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        MRSourceSearchVC *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_generation != generation) return;
        [strongSelf->_rows removeAllObjects];
        for (NSString *sourceID in sourceIDs) {
            NSArray *found = resultsBySource[sourceID] ?: @[];
            [strongSelf->_rows addObjectsFromArray:found];
            if (!found.count) {
                NSString *url = MRWebSourceSearchURL(sourceID, query);
                NSString *label = [NSString stringWithFormat:T(@"Open %@ search in browser", @"Abrir busca de %@ no navegador"), MRWebSourceName(sourceID)];
                NSString *note = errorsBySource[sourceID] ?: T(@"No results could be read from the page", @"Não foi possível ler resultados da página");
                [strongSelf->_rows addObject:[strongSelf shortcut:sourceID title:label url:url subtitle:note]];
            }
        }
        if (!strongSelf->_rows.count) {
            strongSelf->_status = T(@"No results found.", @"Nenhum resultado encontrado.");
        } else {
            strongSelf->_status = T(@"Tap a title to open its source page. Some sites render their search results in the browser.", @"Toque em um título para abrir a página da fonte. Alguns sites exibem os resultados diretamente no navegador.");
        }
        strongSelf.tableView.backgroundView = MREmptyLabel(strongSelf->_status);
        [strongSelf.tableView reloadData];
    });
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)_rows.count;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"source"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"source"];
    MRWebManga *manga = _rows[indexPath.row];
    cell.textLabel.text = manga.title;
    cell.textLabel.textColor = MRText();
    cell.textLabel.font = [UIFont systemFontOfSize:16];
    cell.detailTextLabel.text = manga.shortcut ? [NSString stringWithFormat:@"%@ · %@", manga.sourceName, manga.subtitle ?: @""] : manga.sourceName;
    cell.detailTextLabel.textColor = MRSub();
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.backgroundColor = MRCellBg();
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    MRWebManga *manga = _rows[indexPath.row];
    [self.navigationController pushViewController:[[MRSourceBrowserVC alloc] initWithURL:manga.url title:manga.sourceName] animated:YES];
}
@end
