#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>
#import "../TriggerWords.h"
#include <assert.h>
int main(void) { @autoreleasepool {
 NSArray *positive=@[@"pacman",@"pac-man",@"pac man",@"packman",@"пакман",@"пак-ман",@"пак ман",@"пакмэн",@"пэкман",@"パックマン",@"ぱっくまん",@"팩맨",@"吃豆人",@"小精灵",@"小精靈",@"باك مان",@"باكمان",@"פקמן",@"פאקמן",@"πακμαν",@"πακ-μαν",@"पैकमैन",@"แพคแมน",@"comecocos",
  @"PACMAN",@" Pac-Man\n",@"PAC MAN",@"PackMan",@"ПАКМАН",@"Пак-Ман\n",@"пакма\u0306н",@"بَاك مَان",@"\u200fпакман\u200e",@"\u2066pacman\u2069",@"ｐａｃｍａｎ",@"PaC MaN"];
 for(NSString *word in positive)assert(TriggerWord(word));
 NSArray *negative=@[@"",@"not pacman",@"pacman!",@"pacmans",@"pac",@"password",@"P A C M A N",@"пакман и игра",@"Pac Man Game"];
 for(NSString *word in negative)assert(!TriggerWord(word));
 assert(!TriggerWord(nil));assert([SPSelectionScriptTemplate containsString:@"%@"]);assert(SPTriggerAliases().count>=24);
 printf("PASS: native Foundation trigger normalization (%lu aliases) and script template.\n",(unsigned long)SPTriggerAliases().count);
 } return 0; }
