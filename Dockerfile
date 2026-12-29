FROM python:latest

WORKDIR /app

COPY . .

RUN pip install Django>=5.0 psycopg2>=2.9 djangorestframework>=3.13 requests

CMD [ "python", "manage.py", "runserver", "0.0.0.0:8000"]
    
