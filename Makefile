
.PHONY: up down restart logs psql status clean

up:
	docker compose up -d

down:
	docker compose down

restart:
	docker compose restart

logs:
	docker compose logs -f db

psql:
	docker compose exec db psql -U postgres -d spb_transport

status:
	docker compose ps

# Полное удаление контейнера и данных базы
clean:
	docker compose down -v
