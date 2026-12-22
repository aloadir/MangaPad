#import "MRCore.h"
// Groups are ordinary folders inside the Manga folder, so the app, the PC page and Filza all see the same thing.
NSString *MRSeriesName(NSString *file);                              // "One Piece v03 (2020).cbz" -> "One Piece"; @"" if there's nothing but a number
NSArray *MRSuggestGroups(NSArray *files, NSArray *folders);          // dictionaries with name, files; folders = names of existing groups
NSString *MRSharedName(NSArray *files);                              // series name if all files have the same one, else nil
NSInteger MRMoveInto(NSArray *paths, NSString *folder, NSError **e); // creates the folder; returns how many moved. Main thread.
NSString *MRRenameGroup(NSString *path, NSString *name, NSError **e);// new path, or nil
BOOL MRUngroup(NSString *path, NSError **e);                         // moves everything one level up and removes the folder
