#import "MRWebSources.h"

@implementation MRWebManga
@end

static NSDictionary *MRWebSource(NSString *ident) {
    static NSDictionary *all;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        all = @{
            @"mf": @{ @"name": @"MangaFire", @"home": @"https://mangafire.to/", @"path": @"/title/", @"hosts": @[@".mangafire.to"] },
            @"mg": @{ @"name": @"Mangago", @"home": @"https://www.mangago.me/", @"path": @"/read-manga/", @"hosts": @[@".mangago.me", @".mangago.zone"] },
            @"mh": @{ @"name": @"MangaHere", @"home": @"https://www.mangahere.cc/", @"path": @"/manga/", @"hosts": @[@".mangahere.cc", @".mangahere.co"] },
            @"ds": @{ @"name": @"Demonic Scans", @"home": @"https://demonicscans.org/", @"path": @"/manga/", @"hosts": @[@".demonicscans.org"] }
        };
    });
    return all[ident];
}

NSArray *MRWebSourceIDs(void) {
    return @[@"mf", @"mg", @"mh", @"ds"];
}

NSString *MRWebSourceName(NSString *sourceID) {
    return MRWebSource(sourceID)[@"name"] ?: @"Manga source";
}

NSString *MRWebSourceHomeURL(NSString *sourceID) {
    return MRWebSource(sourceID)[@"home"];
}

NSString *MRWebSourceSearchURL(NSString *sourceID, NSString *query) {
    NSDictionary *s = MRWebSource(sourceID);
    if (!s) return nil;
    NSString *q = MREnc(query ?: @"");
    if ([sourceID isEqualToString:@"mf"])
        return [NSString stringWithFormat:@"https://mangafire.to/browse?keyword=%@&sort=relevance%%3Adesc", q];
    if ([sourceID isEqualToString:@"mg"])
        return [NSString stringWithFormat:@"https://www.mangago.me/r/l_search/?name=%@", q];
    if ([sourceID isEqualToString:@"mh"])
        return [NSString stringWithFormat:@"https://www.mangahere.cc/search?title=%@", q];
    // Use the site's public advanced-search page. The in-app browser remains available
    // when the site changes its search form or requires normal browser interaction.
    return [NSString stringWithFormat:@"https://demonicscans.org/advanced.php?search=%@", q];
}

static NSString *MRHTMLAttribute(NSString *tag, NSString *name) {
    NSString *p = [NSString stringWithFormat:@"\\b%@\\s*=\\s*(['\"])(.*?)\\1", name];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:p options:NSRegularExpressionCaseInsensitive|NSRegularExpressionDotMatchesLineSeparators error:NULL];
    NSTextCheckingResult *m = [re firstMatchInString:tag options:0 range:NSMakeRange(0, tag.length)];
    if (!m || m.numberOfRanges < 3) return nil;
    return [tag substringWithRange:[m rangeAtIndex:2]];
}

static NSString *MRPlainText(NSString *html) {
    NSRegularExpression *scripts = [NSRegularExpression regularExpressionWithPattern:@"<(script|style)\\b[^>]*>.*?</\\1>" options:NSRegularExpressionCaseInsensitive|NSRegularExpressionDotMatchesLineSeparators error:NULL];
    NSString *s = [scripts stringByReplacingMatchesInString:html options:0 range:NSMakeRange(0, html.length) withTemplate:@" "];
    NSRegularExpression *tags = [NSRegularExpression regularExpressionWithPattern:@"<[^>]+>" options:NSRegularExpressionCaseInsensitive error:NULL];
    s = [tags stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@" "];
    NSArray *pairs = @[
        @[@"&amp;", @"&"], @[@"&quot;", @"\""], @[@"&#34;", @"\""], @[@"&#39;", @"'"],
        @[@"&apos;", @"'"], @[@"&lt;", @"<"], @[@"&gt;", @">"], @[@"&nbsp;", @" "],
        @[@"&#8217;", @"'"], @[@"&#8211;", @"-"], @[@"&#8212;", @"—"], @[@"&hellip;", @"…"]
    ];
    for (NSArray *p in pairs) s = [s stringByReplacingOccurrencesOfString:p[0] withString:p[1] options:NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
    s = [s stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    s = [s stringByReplacingOccurrencesOfString:@"\t" withString:@" "];
    while ([s rangeOfString:@"  "].location != NSNotFound) s = [s stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static BOOL MRWebHostBelongs(NSString *host, NSArray *suffixes) {
    NSString *h = host.lowercaseString ?: @"";
    for (NSString *s in suffixes) if ([h isEqualToString:[s substringFromIndex:1]] || [h hasSuffix:s]) return YES;
    return NO;
}

static NSArray *MRParseWebManga(NSString *sourceID, NSData *data) {
    NSDictionary *source = MRWebSource(sourceID);
    if (!source || !data.length) return @[];
    NSString *html = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!html) html = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    if (!html.length) return @[];

    NSString *pattern = @"<a\\b[^>]*href\\s*=\\s*(['\"])(.*?)\\1[^>]*>(.*?)</a>";
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pattern options:NSRegularExpressionCaseInsensitive|NSRegularExpressionDotMatchesLineSeparators error:NULL];
    NSArray *matches = [re matchesInString:html options:0 range:NSMakeRange(0, html.length)];
    NSURL *base = [NSURL URLWithString:source[@"home"]];
    NSMutableArray *out = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];

    for (NSTextCheckingResult *match in matches) {
        if (match.numberOfRanges < 4) continue;
        NSString *href = [html substringWithRange:[match rangeAtIndex:2]];
        if (!href.length || [href hasPrefix:@"#"] || [href hasPrefix:@"javascript:"]) continue;
        NSURL *url = [NSURL URLWithString:href relativeToURL:base].absoluteURL;
        if (!url || ![@[@"http", @"https"] containsObject:url.scheme.lowercaseString]) continue;
        if (!MRWebHostBelongs(url.host, source[@"hosts"])) continue;
        if ([url.path rangeOfString:source[@"path"] options:NSCaseInsensitiveSearch].location == NSNotFound) continue;
        NSString *key = url.absoluteString;
        if ([seen containsObject:key]) continue;

        NSRange fullRange = [match rangeAtIndex:0];
        NSString *anchor = [html substringWithRange:fullRange];
        NSString *inner = [html substringWithRange:[match rangeAtIndex:3]];
        NSString *title = MRPlainText(inner);
        if (!title.length) title = MRHTMLAttribute(anchor, @"title");
        if (!title.length) title = MRHTMLAttribute(anchor, @"aria-label");
        if (title.length < 2 || title.length > 150) continue;
        if ([title.lowercaseString isEqualToString:@"read"] || [title.lowercaseString isEqualToString:@"more"]) continue;

        MRWebManga *item = [MRWebManga new];
        item.sourceID = sourceID;
        item.sourceName = source[@"name"];
        item.title = title;
        item.url = key;
        item.subtitle = item.sourceName;
        NSString *img = MRHTMLAttribute(inner, @"data-src") ?: MRHTMLAttribute(inner, @"src");
        if (img.length) {
            NSURL *cover = [NSURL URLWithString:img relativeToURL:base].absoluteURL;
            if (cover && [@[@"http", @"https"] containsObject:cover.scheme.lowercaseString]) item.coverURL = cover.absoluteString;
        }
        [seen addObject:key];
        [out addObject:item];
        if (out.count >= 60) break;
    }
    return out;
}

MRRequest *MRWebSourceSearch(NSString *sourceID, NSString *query, void (^done)(NSArray *, NSError *)) {
    NSString *url = MRWebSourceSearchURL(sourceID, query);
    if (!url) {
        if (done) done(@[], MRError(@"Unknown manga source."));
        return nil;
    }
    return [[MRHTTP shared] get:url priority:45 done:^(MRResponse *response) {
        if (response.error) {
            if (done) done(@[], response.error);
            return;
        }
        NSArray *items = MRParseWebManga(sourceID, response.data);
        if (done) done(items, nil);
    }];
}
