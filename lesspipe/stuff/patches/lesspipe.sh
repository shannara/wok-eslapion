--- lesspipe.sh.orig
+++ lesspipe.sh
@@ -668,7 +668,7 @@
 isrpm () {
 	if [[ -z "$2" ]]; then
 		if has_cmd rpm; then
-			istemp "rpm -qivp" "$1"
+			istemp "rpm -qip" "$1"
 			contentline
 			[[ $1 == - ]] && set "$t" "$1"
 		fi
