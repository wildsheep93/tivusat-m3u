#!/bin/bash

source /usr/local/etc/tivusat-m3u.conf
cd /run/tivusat-m3u

if [ ! -f $output ]; then
	echo No reference M3U downloading tables...
	echo "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pid=16" 
	timeout 20 curl "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pids=16&msys=$rmsys" > nit.ts
	sleep 30
#	timeout 10  curl "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pid=16" > nit.ts
#	echo "http://$host:8080/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pid=16" 
	timeout 20 curl "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pids=17&msys=$rmsys" > sdt.ts
	sleep 30
#	echo "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pid=17"
	tstables --default-pds EACEM --json-output nit.json nit.ts 
	echo NIT Count: $( tstables --default-pds EACEM nit.ts | grep -c 'Service Id:' )
	tstables --json-output sdt.json sdt.ts 
	echo SDT Count: $( tstables sdt.ts grep -c 'Service:' )
else
	retry=1
	nm3u=$(grep -cE '^#EXTINF:-1' $output)
	while (( $retry < $max_retries )); do
		timeout 20 curl "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pids=16&msys=$rmsys" > nit.ts
		sleep 30
#		echo "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pid=16" 
		nnit=$(tstables --default-pds EACEM nit.ts | grep -c 'Service Id:')
		if (( ${nnit} - ${nm3u} <= 5 && ${nm3u} - ${nnit} <= 5 )); then
		      echo NEW NIT OK...
		      echo NIT Count: "$nnit" vs. old "$nm3u"
		      tstables --default-pds EACEM --json-output nit.json nit.ts
		      break
	        else
		      echo -e "\nNIT Not OK... Downloading new one"
		      timeout 20 curl "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pids=16&msys=$rmsys" > nit.ts
		      sleep 30
		      nnit=$(tstables --default-pds EACEM nit.ts | grep -c 'Service Id:')
		      retry=$((retry+1))
		      continue
		fi
	done
	if (( $retry == $max_retries )); then
		echo Too many tentatives... exiting
		exit 1
	fi
	retry=1
	while (( $retry < $max_retries )); do
		timeout 20 curl "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pids=17&msys=$rmsys" > sdt.ts
		sleep 30
		nsdt=$(tstables sdt.ts | grep -c 'Service:')
		if (( ${nsdt} - ${nm3u} <= 5 && ${nm3u} - ${nsdt} <= 5 )); then
		      echo NEW SDT OK...
		      echo -e "\nSDT Count: "$nsdt" vs. old "$nm3u""
		      tstables --json-output sdt.json sdt.ts
		      break
		else
		      echo SDT Not OK... Downloading new one
		      nnit=$(tstables --default-pds EACEM nit.ts | grep -c 'Service Id:')
		      timeout 20 curl "http://$host:$hport/?src=3&freq=$rfreq&pol=$rpol&sr=$rsym&pids=17&msys=$rmsys" > sdt.ts
		      sleep 30
		      nsdt=$(tstables sdt.ts | grep -c 'Service:')
		      retry=$((retry+1))
		      continue
		fi
	done
	if (( $retry == $max_retries )); then
		echo Too many tentatives... exiting
		exit 1
	fi
fi

echo "#EXTM3U" > "$output"
while IFS='|' read -r nr ser fec freq sym pol del mod ro pids; do
			 [ -z $pids ] && continue
			 echo "#EXTINF:-1,$nr $ser" >> "$output"
			 echo "rtsp://$host:$port/?src=3&freq=$freq&pol=$pol&msys=$del&mtype=$mod&plts=on&sr=$sym&ro=$ro&fec=$fec&pids=$pids" >> "$output"
			 echo "$host" "$port" "$freq" "$pol" "$del" "$mod" "$sym" "$fec" "$pids" 
done < <(tivusat-parser $host $hport)
