{{/* Повна назва застосунку: <ім'я релізу>-django */}}
{{- define "django-app.fullname" -}}
{{ .Release.Name }}-django
{{- end }}

{{/* Мітки, за якими Service і HPA знаходять поди Django */}}
{{- define "django-app.selectorLabels" -}}
app: {{ .Release.Name }}-django
{{- end }}

{{/* Адреса бази: сервіс PostgreSQL із цього чарта */}}
{{- define "django-app.postgresHost" -}}
{{ .Release.Name }}-postgres
{{- end }}
