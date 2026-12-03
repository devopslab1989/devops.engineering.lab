FROM nginx:alpine
COPY index.html /usr/share/nginx/html/index.html
COPY photo.jpg /usr/share/nginx/html/photo.jpg
COPY architecture-flow.png /usr/share/nginx/html/architecture-flow.png
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]