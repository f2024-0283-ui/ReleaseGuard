
# DevOps Flask Application

## Project Description

This project is a Flask-based web application
developed as part of a DevOps project.

It provides a simple homepage, application
health monitoring, version information and
Prometheus-compatible application metrics.

## Technologies Used

- Python
- Flask
- Pytest
- Prometheus Client

## Installation

Clone or download the project.

Create a virtual environment:

    python3 -m venv venv

Activate it:

    source venv/bin/activate

Install dependencies:

    pip install -r requirements.txt

## Running the Application

Run:

    python app.py

The application runs on:

    http://127.0.0.1:5000

## Application Endpoints

| Endpoint | Description |
|----------|-------------|
| / | Displays the homepage |
| /health | Checks application health |
| /version | Displays application version |
| /metrics | Displays Prometheus metrics |

## Testing

Run automated tests using:

    pytest -v

## Application Version

Default version: 1.0.0

The version can be changed using the APP_VERSION
environment variable.

Example:

    APP_VERSION=2.0.0 python app.py
