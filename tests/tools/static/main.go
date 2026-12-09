// 静态站：把 lite 构建产物按单页应用方式端出来（找不到的路径回 index.html）。
// 用 vite preview 也行，但这里不依赖 node_modules，断网也能跑场景。
package main

import (
	"flag"
	"log"
	"net/http"
	"os"
	"path/filepath"
)

func main() {
	listen := flag.String("listen", "127.0.0.1:18096", "监听地址")
	dir := flag.String("dir", ".", "产物目录")
	flag.Parse()

	root, err := filepath.Abs(*dir)
	if err != nil {
		log.Fatalf("bad dir: %v", err)
	}
	if _, err := os.Stat(filepath.Join(root, "index.html")); err != nil {
		log.Fatalf("缺 index.html：%v", err)
	}
	fs := http.FileServer(http.Dir(root))

	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		path := filepath.Join(root, filepath.Clean(r.URL.Path))
		if info, err := os.Stat(path); err == nil && !info.IsDir() {
			fs.ServeHTTP(w, r)
			return
		}
		http.ServeFile(w, r, filepath.Join(root, "index.html"))
	})

	log.Printf("static on %s (dir=%s)", *listen, root)
	if err := http.ListenAndServe(*listen, nil); err != nil {
		log.Fatalf("static error: %v", err)
	}
}
