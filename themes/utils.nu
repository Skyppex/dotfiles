#!/usr/bin/env nu

def gompl [
    template: path
    out: path
]: table<name: string, url: path> -> nothing {
    print -e 10
    let sources = $in | each { |it|
    print -e 11
        ["--datasource", $"($it.name)=($it.url | path expand)"]
    } 
    | flatten

    print -e 12
    gomplate --file $template --out $out ...$sources
}

